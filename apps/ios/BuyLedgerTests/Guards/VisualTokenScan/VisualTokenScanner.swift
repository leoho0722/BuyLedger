//
//  VisualTokenScanner.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import Foundation

/// 找出畫面程式碼中寫死的視覺數值，註解與字串不列入
struct VisualTokenScanner {

    // MARK: - Properties

    /// 要掃描目錄的原始碼，已移除註解與字串
    let sources: SwiftSourceSnapshot<StrippedSwiftSource>
}

// MARK: - Internal Method

extension VisualTokenScanner {

    /// 掃描目錄內全部的 Swift 檔案
    ///
    /// - Returns: 依檔案、行號排序的違規位置
    /// - Throws: 目錄內沒有 Swift 檔、規則的正規表示式無法解析時丟出錯誤
    func findViolations() throws -> [VisualTokenViolation] {
        guard !sources.files.isEmpty else {
            throw VisualTokenScanError.noSources(sources.root.path())
        }
        return try sources.files
            .sorted { $0.relativePath < $1.relativePath }
            .flatMap { try findViolations(in: $0.processed.text, file: $0.relativePath) }
    }

    /// 掃描一個檔案的內容
    ///
    /// - Parameters:
    ///   - source: 已去掉註解與字串的原始碼
    ///   - file: 顯示在結果裡的檔案路徑
    /// - Returns: 依行號排序的違規位置
    /// - Throws: 規則的正規表示式無法解析時丟出錯誤
    func findViolations(in source: String, file: String) throws -> [VisualTokenViolation] {
        try VisualTokenRule.allCases
            .flatMap { rule in
                try source.matches(of: Regex(rule.pattern)).map { match in
                    let start = match.output[1].range?.lowerBound ?? match.range.lowerBound
                    let line = 1 + source[..<start].count(where: { $0 == "\n" })
                    return VisualTokenViolation(file: file, line: line, rule: rule)
                }
            }
            .sorted { $0.line < $1.line }
    }
}
