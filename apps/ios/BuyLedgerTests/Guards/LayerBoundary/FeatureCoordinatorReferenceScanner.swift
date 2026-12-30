//
//  FeatureCoordinatorReferenceScanner.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import Foundation

/// 掃描 Feature 的正式原始碼中引用其他 Feature 的 Coordinator 型別的位置
///
/// - Note: `AppCoordinator` 宣告在 `App/`，由 `AppCoordinatorReferenceScanner` 檢查
struct FeatureCoordinatorReferenceScanner {

    // MARK: - Properties

    /// 已移除註解與字串的 `Features/` 原始碼
    let sources: SwiftSourceSnapshot<StrippedSwiftSource>

    /// Coordinator 型別的宣告；只叫 `Coordinator` 的巢狀型別是系統介面的慣例名稱，不算
    private let declarationPattern =
        #"\b(?:class|struct|enum|actor|protocol)\s+(\w+Coordinator)\b"#

    /// 名稱以 `Coordinator` 結尾的完整字詞，再與宣告的型別比對
    private let referencePattern = #"\b\w+Coordinator\b"#

    // MARK: - Init

    /// 以指定的掃描範圍建立
    ///
    /// - Parameter sources: 已移除註解與字串的 `Features/` 原始碼
    init(sources: SwiftSourceSnapshot<StrippedSwiftSource>) {
        self.sources = sources
    }
}

// MARK: - Nested Types

extension FeatureCoordinatorReferenceScanner {

    /// 引用其他 Feature 的 Coordinator 的單一位置
    struct Violation: Equatable, Sendable {

        /// 相對於 `Features/` 的檔案路徑
        let file: String

        /// 命中行的行號，從 1 起算
        let line: Int

        /// 引用的 Coordinator 型別名稱
        let typeName: String
    }

    /// 掃描結果
    struct ScanResult: Equatable, Sendable {

        /// 掃描到的 Swift 檔案數
        let scannedFileCount: Int

        /// 每個 Coordinator 型別名稱與宣告它的 Feature
        let owners: [String: String]

        /// 所有違規位置，依檔案路徑與行號排序
        let violations: [Violation]
    }
}

// MARK: - Internal Method

extension FeatureCoordinatorReferenceScanner {

    /// 找出每個 Feature 宣告的 Coordinator，以及其他 Feature 引用它們的位置，註解與字串內容不算
    ///
    /// - Parameter files: 以相對於 `Features/` 的路徑為鍵的 Swift 原始碼，路徑第一段是 Feature 名稱
    /// - Returns: 檔案數、Coordinator 的宣告與違規位置
    func scanResult(of files: [String: String]) -> ScanResult {
        scanResult(ofStripped: files.mapValues { StrippedSwiftSource($0).text })
    }

    /// 掃描 `Features/` 的全部 Swift 檔案
    ///
    /// - Returns: 檔案數、Coordinator 的宣告與違規位置
    func scan() -> ScanResult {
        scanResult(ofStripped: sources.strippedSources)
    }
}

// MARK: - Private Method

private extension FeatureCoordinatorReferenceScanner {

    /// 由已移除註解與字串的內容找出 Coordinator 的宣告與違規引用
    ///
    /// - Parameter strippedSources: 以相對於 `Features/` 的路徑為鍵、已移除註解與字串的內容
    /// - Returns: 檔案數、Coordinator 的宣告與違規位置
    func scanResult(ofStripped strippedSources: [String: String]) -> ScanResult {
        var owners: [String: String] = [:]
        for (path, code) in strippedSources {
            for name in declaredCoordinatorNames(in: code) {
                owners[name] = featureName(of: path)
            }
        }

        let hits = strippedSources.flatMap { path, code in
            violations(in: code, path: path, owners: owners)
        }
        return ScanResult(
            scannedFileCount: strippedSources.count,
            owners: owners,
            violations: hits.sorted { ($0.file, $0.line) < ($1.file, $1.line) }
        )
    }

    /// 取得程式碼宣告的 Coordinator 型別名稱
    ///
    /// - Parameter code: 已去掉註解與字串的程式碼
    /// - Returns: 宣告的型別名稱
    func declaredCoordinatorNames(in code: String) -> [String] {
        DependencyConventionMatching.matches(declarationPattern, in: code)
            .compactMap { $0.captures.first.flatMap { $0 } }
    }

    /// 取得檔案所屬的 Feature
    ///
    /// - Parameter path: 相對於 `Features/` 的檔案路徑
    /// - Returns: 路徑的第一段
    func featureName(of path: String) -> String {
        String(path.prefix { $0 != "/" })
    }

    /// 找出一個檔案引用其他 Feature 的 Coordinator 的位置
    ///
    /// - Parameters:
    ///   - code: 已去掉註解與字串的程式碼
    ///   - path: 相對於 `Features/` 的檔案路徑
    ///   - owners: 每個 Coordinator 型別名稱與宣告它的 Feature
    /// - Returns: 違規位置
    func violations(in code: String, path: String, owners: [String: String]) -> [Violation] {
        let feature = featureName(of: path)
        let matches = DependencyConventionMatching.matches(referencePattern, in: code)
        return matches.compactMap { match in
            let typeName = String(code[match.range])
            guard let owner = owners[typeName], owner != feature else {
                return nil
            }
            let line = code[..<match.range.lowerBound].filter(\.isNewline).count + 1
            return Violation(file: path, line: line, typeName: typeName)
        }
    }
}
