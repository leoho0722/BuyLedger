//
//  FxFeatureDisplayTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/11/25.
//

import Foundation
import Testing

@testable import BuyLedger

/// `FxFeature.State` 的單元測試，涵蓋匯率換算文案與來源副標
struct FxFeatureDisplayTests {

    /// 驗證 State 在英文與正體中文下顯示來源幣別與四位小數匯率
    ///
    /// - Parameter language: 解析換算說明的 App 語言
    @Test(arguments: [AppLanguage.english, .traditionalChinese])
    func conversionLabel_有匯率_顯示來源幣別與四位小數匯率(language: AppLanguage) {
        // Given
        let snapshot = FxRateSnapshot(
            date: Date(timeIntervalSince1970: 0),
            base: .krw,
            rates: [.twd: Decimal(sign: .plus, exponent: -3, significand: 24)]
        )
        let state = FxFeature.State(fromCurrency: .krw, snapshot: snapshot)

        // When
        let label = state.conversionLabel(locale: language.locale)

        // Then
        #expect(label.key == "fx.rates.label.conversionRate")
        #expect(language.resolve(label) == "1 KRW = 0.0240 TWD")
    }

    /// 驗證 State 沒有匯率時在匯率位置顯示破折號
    ///
    /// - Parameter language: 解析換算說明的 App 語言
    @Test(arguments: [AppLanguage.english, .traditionalChinese])
    func conversionLabel_無匯率_匯率位置顯示破折號(language: AppLanguage) {
        // Given
        let state = FxFeature.State(fromCurrency: .usd)

        // When
        let label = state.conversionLabel(locale: language.locale)

        // Then
        #expect(label.key == "fx.rates.label.conversionRate")
        #expect(language.resolve(label) == "1 USD = — TWD")
    }

    /// 驗證 State 尚未取得快照時依英文與正體中文顯示尚未連線
    ///
    /// - Parameter scenario: 解析語言與完整預期文字
    @Test(arguments: [
        SubtitleScenario(language: .traditionalChinese, expected: "尚未連線"),
        SubtitleScenario(language: .english, expected: "Not connected"),
    ])
    func rateSourceSubtitle_無快照_顯示尚未連線(scenario: SubtitleScenario) {
        // Given
        let state = FxFeature.State()

        // When
        let subtitle = state.rateSourceSubtitle(locale: scenario.language.locale)

        // Then
        #expect(subtitle.key == "fx.rates.label.connected")
        #expect(scenario.language.resolve(subtitle) == scenario.expected)
    }

    /// 驗證 State 有快照時顯示來源名稱與非空的時間文字
    ///
    /// - Parameter language: 解析來源副標的 App 語言
    /// - Note: 快照時間沿用系統時區，各機器輸出可能不同，因此不斷言完整時間文字
    @Test(arguments: [AppLanguage.english, .traditionalChinese])
    func rateSourceSubtitle_有快照_顯示來源與非空時間(language: AppLanguage) {
        // Given
        let snapshot = FxRateSnapshot(
            date: Date(timeIntervalSince1970: 1_777_000_000),
            base: .twd,
            rates: [:]
        )
        let state = FxFeature.State(snapshot: snapshot)
        let expectedPrefix = "ExchangeRate-API · "

        // When
        let subtitle = state.rateSourceSubtitle(locale: language.locale)

        // Then
        let text = language.resolve(subtitle)
        let timestamp = text.dropFirst(expectedPrefix.count)
        #expect(subtitle.key == "fx.rates.label.sourceTimestamp")
        #expect(text.hasPrefix(expectedPrefix))
        #expect(timestamp.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false)
    }
}

// MARK: - Nested Types

extension FxFeatureDisplayTests {

    /// 匯率副標的解析語言與字面值預期
    struct SubtitleScenario: Sendable {

        /// 解析副標的 App 語言
        let language: AppLanguage

        /// 該語言下的完整預期文字
        let expected: String
    }
}
