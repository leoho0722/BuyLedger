//
//  HeatmapColorsetTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/26.
//

import Foundation
import Testing

@testable import BuyLedger

/// 熱力圖色彩資源的單元測試，讀取資源目錄確認每一級都有四種外觀的色值
struct HeatmapColorsetTests {

    // spectra-scenario: design-system-color-contrast / Every heatmap resource covers all required variants
    /// 驗證每一級的底色與數字都定義淺色、深色與兩者的提高對比，沒有缺少的外觀
    ///
    /// - Parameter depth: 要驗證的熱力圖級數
    /// - Throws: 讀取或解析色彩資源失敗時丟出錯誤
    @Test(arguments: BLHeatmapDepth.allCases)
    func colorset_熱力圖每一級_定義四種外觀(depth: BLHeatmapDepth) throws {
        // Given
        let names = ["Background", "Numeral"].map { "BLHeatmapLevel\(depth.rawValue)\($0)" }
        let expected: Set<Set<String>> = [[], ["dark"], ["high"], ["dark", "high"]]

        // When
        let appearances = try names.map(definedAppearances(of:))

        // Then
        for (name, defined) in zip(names, appearances) {
            #expect(defined == expected, "\(name) 定義的外觀是 \(defined)")
        }
    }
}

// MARK: - Nested Types

private extension HeatmapColorsetTests {

    /// 色彩資源的內容
    struct Colorset: Decodable {

        /// 各外觀的色值
        let colors: [Variant]
    }

    /// 一種外觀的色值
    struct Variant: Decodable {

        /// 套用這個色值的外觀，預設外觀沒有這個欄位
        let appearances: [Appearance]?

        /// 色值；只列出外觀而沒有色值時解析失敗
        let color: ColorValue
    }

    /// 色值
    struct ColorValue: Decodable {

        /// 各色版的值，例如 `red`
        let components: [String: String]
    }

    /// 外觀的一個條件
    struct Appearance: Decodable {

        /// 條件的值，例如 `dark` 或 `high`
        let value: String
    }
}

// MARK: - Private Method

private extension HeatmapColorsetTests {

    /// 讀取色彩資源定義的外觀
    ///
    /// - Parameter name: 色彩資源的名稱
    /// - Returns: 每種外觀的條件組合，預設外觀是空集合
    /// - Throws: 讀取或解析失敗時丟出錯誤
    func definedAppearances(of name: String) throws -> Set<Set<String>> {
        let file = TestPaths().iosRoot
            .appending(path: "BuyLedger/Resources/Assets.xcassets/\(name).colorset/Contents.json")
        let colorset = try JSONDecoder().decode(Colorset.self, from: Data(contentsOf: file))
        return Set(colorset.colors.map { Set(($0.appearances ?? []).map(\.value)) })
    }
}
