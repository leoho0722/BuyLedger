//
//  BottomBarPlacementScanTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/11/3.
//

import Foundation
import Testing

/// 生產碼不使用 `.bottomBar` 的原始碼掃描，底部工具列會被 compact 的分頁列蓋住，iPad 可拖曳視窗的下緣也可能超出螢幕
struct BottomBarPlacementScanTests {

    /// 驗證移除註解與字串後，App target 的生產碼不出現 `.bottomBar`，且掃描到的 `.swift` 檔數大於零
    ///
    /// - Throws: 正規表示式無法建立、目錄無法列舉或原始檔讀取失敗時丟出錯誤
    @Test
    func bottomBarPlacement_生產碼_不出現bottomBar() throws {
        // Given
        let snapshot = try GuardSourceSnapshots.strippedApp.get()
        let expression = try NSRegularExpression(pattern: #"\.bottomBar\b"#)

        // When
        let scan = Self.countMatches(of: expression, in: snapshot)

        // Then
        #expect(scan.fileCount > 0, "\(snapshot.root.lastPathComponent) 沒有 .swift 檔可掃描")
        #expect(
            scan.matchCount == 0,
            "\(snapshot.root.lastPathComponent) 的 .bottomBar 命中 \(scan.matchCount) 處"
        )
    }
}

// MARK: - Private Method

private extension BottomBarPlacementScanTests {

    /// 對剝除註解與字串後的完整檔案內容計算命中次數
    ///
    /// - Parameters:
    ///   - expression: 要比對剝除後原始碼的正規表示式
    ///   - snapshot: 剝除註解與字串後的原始碼
    /// - Returns: 掃描的 `.swift` 檔數與命中總數
    static func countMatches(
        of expression: NSRegularExpression,
        in snapshot: SwiftSourceSnapshot<StrippedSwiftSource>
    ) -> (fileCount: Int, matchCount: Int) {
        var matchCount = 0
        for file in snapshot.files {
            let code = file.processed.text
            let range = NSRange(code.startIndex..<code.endIndex, in: code)
            matchCount += expression.numberOfMatches(in: code, range: range)
        }
        return (fileCount: snapshot.files.count, matchCount: matchCount)
    }
}
