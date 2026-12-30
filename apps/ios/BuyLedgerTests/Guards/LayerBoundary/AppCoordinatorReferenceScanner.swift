//
//  AppCoordinatorReferenceScanner.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import Foundation

/// 掃描正式原始碼中引用 `AppCoordinator` 型別的位置
struct AppCoordinatorReferenceScanner {

    // MARK: - Properties

    /// 已移除註解與字串的 App 正式原始碼
    let sources: SwiftSourceSnapshot<StrippedSwiftSource>

    /// 型別名的完整字詞比對，名稱相近的識別字不算
    private let typeNamePattern = #"\bAppCoordinator\b"#

    // MARK: - Init

    /// 以指定的掃描範圍建立
    ///
    /// - Parameter sources: 已移除註解與字串的原始碼
    init(sources: SwiftSourceSnapshot<StrippedSwiftSource>) {
        self.sources = sources
    }
}

// MARK: - Nested Types

extension AppCoordinatorReferenceScanner {

    /// 引用型別名的單一位置
    struct Hit: Equatable, Sendable {

        /// 相對於 `BuyLedger/` 的檔案路徑
        let file: String

        /// 命中行的行號，從 1 起算
        let line: Int
    }

    /// 掃描結果
    struct ScanResult: Equatable, Sendable {

        /// 掃描到的 Swift 檔案數
        let scannedFileCount: Int

        /// 所有命中位置，依檔案路徑與行號排序
        let hits: [Hit]
    }
}

// MARK: - Internal Method

extension AppCoordinatorReferenceScanner {

    /// 找出原始碼中引用型別名的行號，註解與字串內容不算
    ///
    /// - Parameter source: 要掃描的 Swift 原始碼
    /// - Returns: 命中的行號，從 1 起算
    func referenceLines(in source: String) -> [Int] {
        referenceLines(in: StrippedSwiftSource(source))
    }

    /// 掃描 App target 的全部 Swift 檔案
    ///
    /// - Returns: 掃描檔數與引用型別名的位置
    func scan() -> ScanResult {
        let hits = sources.files.flatMap { file in
            referenceLines(in: file.processed).map { Hit(file: file.relativePath, line: $0) }
        }
        let sortedHits = hits.sorted { ($0.file, $0.line) < ($1.file, $1.line) }
        return ScanResult(scannedFileCount: sources.files.count, hits: sortedHits)
    }
}

// MARK: - Private Method

private extension AppCoordinatorReferenceScanner {

    /// 找出已移除註解與字串的原始碼中引用型別名的行號
    ///
    /// - Parameter source: 已移除註解與字串的原始碼
    /// - Returns: 命中的行號，從 1 起算
    func referenceLines(in source: StrippedSwiftSource) -> [Int] {
        var lines: [Int] = []
        for (index, code) in source.lines.enumerated() {
            if code.range(of: typeNamePattern, options: .regularExpression) != nil {
                lines.append(index + 1)
            }
        }
        return lines
    }
}
