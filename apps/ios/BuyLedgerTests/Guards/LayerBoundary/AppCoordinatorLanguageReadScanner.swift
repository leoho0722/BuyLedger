//
//  AppCoordinatorLanguageReadScanner.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/10/30.
//

import Foundation

/// 掃描功能目錄中宣告 View 且由 AppCoordinator 讀取語言的位置，供語言讀取守門使用
struct AppCoordinatorLanguageReadScanner {

    // MARK: - Properties

    /// 已移除註解與字串的 App 正式原始碼
    let sources: SwiftSourceSnapshot<StrippedSwiftSource>

    /// 宣告 SwiftUI 視圖的程式碼標記，涵蓋 `struct X: View` 與 `extension X: View`
    private let viewDeclarationMarker = ": View"

    /// 由根 Coordinator 讀取語言的寫法，只有根畫面可以使用
    private let rootLanguageMarker = "oordinator.language"

    // MARK: - Init

    /// 以指定的掃描範圍建立
    ///
    /// - Parameter sources: 已移除註解與字串的 App 正式原始碼
    init(sources: SwiftSourceSnapshot<StrippedSwiftSource>) {
        self.sources = sources
    }
}

// MARK: - Nested Types

extension AppCoordinatorLanguageReadScanner {

    /// 由 AppCoordinator 讀取語言的單一位置
    struct Hit: Equatable, Sendable {

        /// 相對於 `BuyLedger/` 的檔案路徑
        let file: String

        /// 命中行的行號，從 1 起算
        let line: Int
    }

    /// 語言讀取掃描結果
    struct ScanResult: Equatable, Sendable {

        /// 掃描到的 Swift 檔案數
        let scannedFileCount: Int

        /// 所有命中位置，依檔案路徑與行號排序
        let hits: [Hit]
    }
}

// MARK: - Internal Method

extension AppCoordinatorLanguageReadScanner {

    /// 掃描功能目錄內宣告 View 的 Swift 檔案，回傳掃描檔數與由 AppCoordinator 讀取語言的位置
    ///
    /// - Returns: 掃描結果，命中位置含根導覽宿主，由呼叫端與白名單比對
    func scan() -> ScanResult {
        let files = sources.files.filter { $0.relativePath.hasPrefix("Features/") }
        var hits: [Hit] = []

        for file in files {
            let lines = file.processed.lines
            guard lines.contains(where: { $0.contains(viewDeclarationMarker) }) else {
                continue
            }
            for (index, line) in lines.enumerated() where readsAppCoordinatorLanguage(line) {
                hits.append(Hit(file: file.relativePath, line: index + 1))
            }
        }

        let sortedHits = hits.sorted { ($0.file, $0.line) < ($1.file, $1.line) }
        return ScanResult(scannedFileCount: files.count, hits: sortedHits)
    }

    /// 把命中位置格式化為附帶行號的說明，供測試失敗訊息使用
    ///
    /// - Parameter hits: 掃描命中的位置
    /// - Returns: 以頓號分隔的「檔案:行號」清單
    func describe(_ hits: [Hit]) -> String {
        hits.map { "\($0.file):\($0.line)" }.joined(separator: "、")
    }
}

// MARK: - Private Method

private extension AppCoordinatorLanguageReadScanner {

    /// 判斷單行程式碼是否由 AppCoordinator 讀取語言
    ///
    /// - Parameter line: 已去除註解與字串的程式碼行
    /// - Returns: 命中禁止讀法時為 `true`
    func readsAppCoordinatorLanguage(_ line: String) -> Bool {
        line.contains(rootLanguageMarker)
    }
}
