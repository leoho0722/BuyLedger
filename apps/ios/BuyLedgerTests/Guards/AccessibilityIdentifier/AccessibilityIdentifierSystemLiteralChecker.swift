//
//  AccessibilityIdentifierSystemLiteralChecker.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/11/13.
//

import Foundation

/// 檢查範圍外的原始檔是否以字串字面值重寫 `SystemAccessibilityID` 已宣告的系統 identifier
struct AccessibilityIdentifierSystemLiteralChecker {

    // MARK: - Properties

    /// App 與 UI 測試 target 在命名空間目錄之外的原始檔
    let files: [AccessibilityIdentifierScanner.SourceFile]

    /// 宣告系統 identifier 的檔案相對路徑
    let systemIdentifierPath: String

    /// 系統 identifier 型別的名稱
    private let typeName = "SystemAccessibilityID"

    // MARK: - Init

    /// 以範圍外的原始檔與系統 identifier 檔的路徑建立
    ///
    /// - Parameters:
    ///   - files: App 與 UI 測試 target 在命名空間目錄之外的原始檔
    ///   - systemIdentifierPath: 宣告系統 identifier 的檔案相對路徑
    init(files: [AccessibilityIdentifierScanner.SourceFile], systemIdentifierPath: String) {
        self.files = files
        self.systemIdentifierPath = systemIdentifierPath
    }
}

// MARK: - Internal Method

extension AccessibilityIdentifierSystemLiteralChecker {

    /// 找出範圍外檔案中與系統 identifier 完全相同的字串字面值
    ///
    /// - Returns: 系統 identifier 字面值違規；檔案不存在或沒有宣告任何值時為一筆空掃描違規
    /// - Note: 受檢值取自系統 identifier 檔的每個 `static let` 常數，空字串不算；該檔本身不檢查
    func violations() -> [AccessibilityIdentifierScanner.Violation] {
        let names = constantNames()
        guard !names.isEmpty else {
            return [emptyViolation()]
        }
        return files
            .filter { $0.relativePath != systemIdentifierPath }
            .flatMap { literalViolations(in: $0, names: names) }
    }
}

// MARK: - Private Method

private extension AccessibilityIdentifierSystemLiteralChecker {

    /// 讀出系統 identifier 檔的受檢值，以值對應常數名稱
    ///
    /// - Returns: 值對應常數名稱；同值的常數取先宣告者，檔案不存在或沒有受檢值時為空
    func constantNames() -> [String: String] {
        guard let file = files.first(where: { $0.relativePath == systemIdentifierPath }) else {
            return [:]
        }
        let model = AccessibilityIdentifierSourceModel(
            text: file.text,
            blankedText: file.blankedText
        )
        guard model.isAligned else {
            return [:]
        }
        let constants = model.fixedConstants(
            in: model.tokens.indices,
            endLimit: model.original.count
        )
        var names: [String: String] = [:]
        for constant in constants {
            guard !constant.value.isEmpty, names[constant.value] == nil else {
                continue
            }
            names[constant.value] = constant.name
        }
        return names
    }

    /// 系統 identifier 檔不存在或沒有受檢值的空掃描違規
    ///
    /// - Returns: 空掃描違規
    func emptyViolation() -> AccessibilityIdentifierScanner.Violation {
        AccessibilityIdentifierScanner.Violation(
            rule: .emptyScan,
            path: systemIdentifierPath,
            line: 1,
            subject: "\(typeName).(掃描)",
            value: "",
            detail: "系統 identifier 檔 \(systemIdentifierPath) 不存在或沒有宣告任何值"
        )
    }

    /// 找出一個範圍外檔案中與受檢值完全相同的字串字面值
    ///
    /// - Parameters:
    ///   - file: 範圍外的原始檔
    ///   - names: 值對應常數名稱
    /// - Returns: 系統 identifier 字面值違規；遮罩後與原文長度不一致的檔案不檢查，由位置檢查回報
    func literalViolations(
        in file: AccessibilityIdentifierScanner.SourceFile,
        names: [String: String]
    ) -> [AccessibilityIdentifierScanner.Violation] {
        let model = AccessibilityIdentifierSourceModel(
            text: file.text,
            blankedText: file.blankedText
        )
        guard model.isAligned else {
            return []
        }
        let gapStarts = [0] + model.tokens.map(\.end)
        let gapEnds = model.tokens.map(\.start) + [model.original.count]
        var violations: [AccessibilityIdentifierScanner.Violation] = []
        for (start, end) in zip(gapStarts, gapEnds) {
            guard case .literal(let value) = model.gap(from: start, to: end),
                  let name = names[value] else {
                continue
            }
            violations.append(
                AccessibilityIdentifierScanner.Violation(
                    rule: .systemIdentifierLiteral,
                    path: file.relativePath,
                    line: model.line(at: model.skipTrivia(from: start, to: end)),
                    subject: "\(typeName).\(name)",
                    value: value,
                    detail: "系統 identifier 應引用 \(typeName).\(name)，不寫字面值"
                )
            )
        }
        return violations
    }
}
