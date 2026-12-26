//
//  DesignSystemSharedReferenceScanner.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import Foundation

/// 掃描設計系統是否引用共用 Kotlin 模組或承載共用 Store 的型別
enum DesignSystemSharedReferenceScanner {

    // MARK: - Properties

    /// 共用 Kotlin 模組名稱的比對，涵蓋 `import` 與完整限定名稱
    private static let sharedModulePattern = #"BuyLedgerShared\w*"#
}

// MARK: - Nested Types

extension DesignSystemSharedReferenceScanner {

    /// 單一違規引用
    struct Violation: Equatable, Sendable {

        /// 相對於設計系統目錄的檔案路徑
        let file: String

        /// 命中行的行號，從 1 起算
        let line: Int

        /// 命中的模組或型別名稱
        let reference: String
    }

    /// 掃描結果
    struct ScanResult: Equatable, Sendable {

        /// 掃描到的 Swift 檔案數
        let scannedFileCount: Int

        /// 所有違規引用，依檔案路徑與行號排序
        let violations: [Violation]
    }
}

// MARK: - Internal Method

extension DesignSystemSharedReferenceScanner {

    /// 找出一份原始碼引用共用模組或 Store 宿主型別的位置，註解與字串內容不算
    ///
    /// - Parameters:
    ///   - source: 要掃描的 Swift 原始碼
    ///   - file: 回報違規時使用的檔案路徑
    ///   - hostTypeNames: 承載共用 Store 的型別名稱
    /// - Returns: 依出現順序排列的違規引用
    /// - Throws: 正規表示式建立失敗時丟出錯誤
    static func violations(
        in source: String,
        file: String,
        hostTypeNames: Set<String>
    ) throws -> [Violation] {
        let names = [sharedModulePattern]
            + hostTypeNames.sorted().map(NSRegularExpression.escapedPattern(for:))
        let expression = try NSRegularExpression(
            pattern: #"\b(?:"# + names.joined(separator: "|") + #")\b"#
        )
        var mode = SwiftSourceStripping.StripMode.normal
        var violations: [Violation] = []

        for (index, rawLine) in source.components(separatedBy: "\n").enumerated() {
            let code = SwiftSourceStripping.stripCommentsAndStrings(from: rawLine, mode: &mode)
            let range = NSRange(code.startIndex..<code.endIndex, in: code)
            for match in expression.matches(in: code, range: range) {
                guard let matchRange = Range(match.range, in: code) else {
                    continue
                }
                violations.append(
                    Violation(file: file, line: index + 1, reference: String(code[matchRange]))
                )
            }
        }
        return violations
    }

    /// 掃描設計系統目錄的全部 Swift 檔案
    ///
    /// - Returns: 掃描檔數與違規引用
    /// - Throws: 目錄列舉、原始檔讀取或正規表示式建立失敗時丟出錯誤
    static func scan() throws -> ScanResult {
        let root = LayerBoundaryScanner.designSystemRoot
        let files = try SwiftSourceFiles.swiftFiles(under: root)
        let hostTypeNames = try LayerBoundaryScanner.sharedStoreTopLevelDeclarationNames()
        var found: [Violation] = []

        for file in files {
            found += try violations(
                in: String(contentsOf: file, encoding: .utf8),
                file: SwiftSourceFiles.relativePath(of: file, under: root),
                hostTypeNames: hostTypeNames
            )
        }

        let sorted = found.sorted { ($0.file, $0.line) < ($1.file, $1.line) }
        return ScanResult(scannedFileCount: files.count, violations: sorted)
    }
}
