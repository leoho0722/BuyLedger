//
//  TestSuiteIntegrityTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/7/29.
//

import Foundation
import Testing

/// 測試套件完整性的單元測試，以移除整行註解後的原始碼檢查網址憑證內插
struct TestSuiteIntegrityTests {

    /// 驗證移除整行註解後的 App target 全文中，字串內插不放入名稱含 `url`／`request` (不分大小寫) 的識別字或成員存取，避免網址中的憑證外洩
    ///
    /// - Throws: 建立正規表示式失敗、目錄無法列舉 (`#require` 失敗) 或原始碼讀取失敗時丟出錯誤
    @Test
    func credentialBearingURLInterpolations_生產碼憑證網址內插_不存在() throws {
        // Given
        let pattern = #"(?i)\\\([^\n)]*\b\w*(?:url|request)\w*\b[^\n)]*\)"#
        let root = productionRoot

        // When
        let scan = try countMatches(pattern: pattern, under: root)

        // Then
        #expect(scan.fileCount > 0, "\(root.lastPathComponent) 沒有 .swift 檔可掃描")
        #expect(scan.matchCount == 0, "\(root.lastPathComponent) 的憑證識別字內插命中 \(scan.matchCount) 處")
    }
}

// MARK: - Private Method

private extension TestSuiteIntegrityTests {

    /// App target 的掃描目錄
    var productionRoot: URL {
        TestPaths.iosRoot.appending(path: "BuyLedger")
    }

    /// 遞迴讀取目錄下的 .swift 檔，移除整行註解後以完整檔案內容計算命中次數
    ///
    /// - Parameters:
    ///   - pattern: 要比對移除註解後原始碼的正規表示式
    ///   - root: 遞迴掃描的資料夾
    /// - Returns: 掃描的 .swift 檔數與命中總數
    /// - Throws: 正規表示式建立失敗、掃描目錄無法列舉 (`#require` 失敗) 或原始檔讀取失敗時丟出錯誤
    func countMatches(
        pattern: String,
        under root: URL
    ) throws -> (fileCount: Int, matchCount: Int) {
        let expression = try NSRegularExpression(pattern: pattern)
        let enumerator = try #require(
            FileManager.default.enumerator(at: root, includingPropertiesForKeys: nil)
        )

        var fileCount = 0
        var matchCount = 0
        for case let file as URL in enumerator where file.pathExtension == "swift" {
            fileCount += 1
            let source = try String(contentsOf: file, encoding: .utf8)
            let uncommentedSource = source
                .components(separatedBy: "\n")
                .filter { !isCommentLine($0) }
                .joined(separator: "\n")
            let range = NSRange(
                uncommentedSource.startIndex..<uncommentedSource.endIndex,
                in: uncommentedSource
            )
            matchCount += expression.numberOfMatches(in: uncommentedSource, range: range)
        }
        return (fileCount: fileCount, matchCount: matchCount)
    }

    /// 判斷去掉前後空白後是否以 `//` 開頭，涵蓋 `///` 文件註解與 `// MARK:` 分區
    ///
    /// - Parameter line: 要檢查的原始碼行
    /// - Returns: 以 `//` 開頭時為 `true`
    func isCommentLine(_ line: String) -> Bool {
        line.trimmingCharacters(in: .whitespaces).hasPrefix("//")
    }
}
