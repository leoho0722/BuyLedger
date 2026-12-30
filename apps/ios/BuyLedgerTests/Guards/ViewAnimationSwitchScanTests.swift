//
//  ViewAnimationSwitchScanTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/11/13.
//

import Foundation
import Testing

/// UI 測試模式只由 harness 關閉 UIView 動畫，App 不得重新開啟的原始碼守門
struct ViewAnimationSwitchScanTests {

    /// 驗證 App 僅在 UI 測試 harness 以原參數接上 UIView 動畫開關一次
    ///
    /// - Throws: 正規表示式無法建立、目錄無法列舉或原始檔讀取失敗時丟出錯誤
    @Test
    func uiViewSetAnimationsEnabled_生產碼_只在UI測試harness以參數接線一次() throws {
        // Given
        let snapshot = try GuardSourceSnapshots.strippedApp.get()
        let expression = try NSRegularExpression(
            pattern: #"\bUIView\s*\.\s*setAnimationsEnabled\s*\(\s*\$0\s*\)"#
        )

        // When
        let matchCounts = Self.countMatches(of: expression, in: snapshot)

        // Then
        #expect(
            matchCounts == ["App/Testing/BLUITestHarness.swift": 1],
            "UIView.setAnimationsEnabled($0) 的命中位置與次數：\(matchCounts)"
        )
    }

    /// 驗證 App 原始碼的動畫開關呼叫只有 harness 的接線與判斷函式各一處，避免 harness 內外以型別、別名或非字面值參數改動設定
    ///
    /// - Throws: 正規表示式無法建立、目錄無法列舉或原始檔讀取失敗時丟出錯誤
    @Test
    func setAnimationsEnabled_生產碼_只在harness接線與判斷各出現一次() throws {
        // Given
        let snapshot = try GuardSourceSnapshots.strippedApp.get()
        let expression = try NSRegularExpression(pattern: #"\bsetAnimationsEnabled\s*\("#)

        // When
        let matchCounts = Self.countMatches(of: expression, in: snapshot)

        // Then
        #expect(
            matchCounts == ["App/Testing/BLUITestHarness.swift": 2],
            "setAnimationsEnabled 的命中位置與次數：\(matchCounts)"
        )
    }

    /// 驗證 App 不以字面值重新開啟 UIView 動畫
    ///
    /// - Throws: 正規表示式無法建立、目錄無法列舉或原始檔讀取失敗時丟出錯誤
    @Test
    func setAnimationsEnabledTrue_生產碼_不出現() throws {
        // Given
        let snapshot = try GuardSourceSnapshots.strippedApp.get()
        let expression = try NSRegularExpression(pattern: #"\bsetAnimationsEnabled\s*\(\s*true\b"#)

        // When
        let matchCounts = Self.countMatches(of: expression, in: snapshot)

        // Then
        #expect(matchCounts == [:], "setAnimationsEnabled(true 的命中位置與次數：\(matchCounts)")
    }
}

// MARK: - Private Method

private extension ViewAnimationSwitchScanTests {

    /// 對剝除註解與字串後的原始碼按相對路徑計算命中次數
    ///
    /// - Parameters:
    ///   - expression: 要比對剝除後原始碼的正規表示式
    ///   - snapshot: 剝除註解與字串後的原始碼
    /// - Returns: 各命中檔案的相對路徑及次數
    static func countMatches(
        of expression: NSRegularExpression,
        in snapshot: SwiftSourceSnapshot<StrippedSwiftSource>
    ) -> [String: Int] {
        var matchCounts: [String: Int] = [:]
        for file in snapshot.files {
            let code = file.processed.text
            let range = NSRange(code.startIndex..<code.endIndex, in: code)
            let matchCount = expression.numberOfMatches(in: code, range: range)
            guard matchCount > 0 else {
                continue
            }
            matchCounts[file.relativePath] = matchCount
        }
        return matchCounts
    }
}
