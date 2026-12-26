//
//  AppCoordinatorReferenceScanner.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import Foundation

/// 掃描正式原始碼中引用 `AppCoordinator` 型別的位置
enum AppCoordinatorReferenceScanner {

    // MARK: - Properties

    /// 型別名的完整字詞比對，名稱相近的識別字不算
    private static let typeNamePattern = #"\bAppCoordinator\b"#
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
    static func referenceLines(in source: String) -> [Int] {
        var mode = SwiftSourceStripping.StripMode.normal
        var lines: [Int] = []
        for (index, rawLine) in source.components(separatedBy: "\n").enumerated() {
            let code = SwiftSourceStripping.stripCommentsAndStrings(from: rawLine, mode: &mode)
            if code.range(of: typeNamePattern, options: .regularExpression) != nil {
                lines.append(index + 1)
            }
        }
        return lines
    }

    /// 掃描 App target 的全部 Swift 檔案
    ///
    /// - Returns: 掃描檔數與引用型別名的位置
    /// - Throws: 目錄列舉或原始檔讀取失敗時丟出錯誤
    static func scan() throws -> ScanResult {
        let productionRoot = TestPaths.iosRoot.appending(path: "BuyLedger")
        let files = try SwiftSourceFiles.swiftFiles(under: productionRoot)
        var hits: [Hit] = []

        for file in files {
            let source = try String(contentsOf: file, encoding: .utf8)
            let relativePath = SwiftSourceFiles.relativePath(of: file, under: productionRoot)
            hits += referenceLines(in: source).map { Hit(file: relativePath, line: $0) }
        }

        let sortedHits = hits.sorted { ($0.file, $0.line) < ($1.file, $1.line) }
        return ScanResult(scannedFileCount: files.count, hits: sortedHits)
    }
}
