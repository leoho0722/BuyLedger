//
//  FullTimestampFormatStyleTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/11/25.
//

import Foundation
import Testing

@testable import BuyLedger

/// `FullTimestampFormatStyle` 的單元測試
struct FullTimestampFormatStyleTests {

    /// 驗證注入東十四區時區時顯示當地時間，不跟隨執行環境的時區，兩種語言的文字相同
    ///
    /// - Parameter localeIdentifier: App 語言對應的 locale 識別字
    /// - Throws: 測試日期解析或時區建立失敗時丟出錯誤
    @Test(arguments: ["zh_TW", "en_US"])
    func fullTimestamp_東十四區時區_顯示當地時間不跟隨執行環境(localeIdentifier: String) throws {
        // Given
        let timeZone = try #require(TimeZone(identifier: "Pacific/Kiritimati"))
        let date = try Date("2026-04-26T00:30:00Z", strategy: .iso8601)
        let locale = Locale(identifier: localeIdentifier)

        // When
        let text = date.formatted(.fullTimestamp(timeZone: timeZone, locale: locale))

        // Then
        #expect(text == "2026/04/26 14:30:00")
    }

    /// 驗證注入加十四小時的固定偏移時區時，顯示當地日期並保留秒數
    ///
    /// - Parameter localeIdentifier: App 語言對應的 locale 識別字
    /// - Throws: 測試日期解析或時區建立失敗時丟出錯誤
    @Test(arguments: ["zh_TW", "en_US"])
    func fullTimestamp_加十四小時固定偏移_顯示當地日期並保留秒數(localeIdentifier: String) throws {
        // Given
        let timeZone = try #require(TimeZone(secondsFromGMT: 14 * 60 * 60))
        let date = try Date("2026-04-30T00:00:37Z", strategy: .iso8601)
        let locale = Locale(identifier: localeIdentifier)

        // When
        let text = date.formatted(.fullTimestamp(timeZone: timeZone, locale: locale))

        // Then
        #expect(text == "2026/04/30 14:00:37")
    }

    // spectra-scenario: app-localization / The editor timestamp keeps the Gregorian year under another calendar system
    /// 驗證 locale 帶民國曆或佛曆時，年份仍以西曆顯示為 2026，不變成 115 或 2569
    ///
    /// - Parameter localeIdentifier: 帶有曆法設定的 locale 識別字
    /// - Throws: 測試日期解析或時區建立失敗時丟出錯誤
    @Test(arguments: [
        "zh_TW@calendar=roc",
        "en_US@calendar=roc",
        "zh_TW@calendar=buddhist",
        "en_US@calendar=buddhist",
    ])
    func fullTimestamp_locale帶非西曆曆法_仍以西曆顯示年份(localeIdentifier: String) throws {
        // Given
        let timeZone = try #require(TimeZone(identifier: "Asia/Taipei"))
        let date = try Date("2026-04-26T06:30:00Z", strategy: .iso8601)
        let locale = Locale(identifier: localeIdentifier)

        // When
        let text = date.formatted(.fullTimestamp(timeZone: timeZone, locale: locale))

        // Then
        #expect(text == "2026/04/26 14:30:00")
    }

    /// 驗證年份不足四位時補零到四位
    ///
    /// - Parameter scenario: App 語言的 locale、西曆年份與預期文字
    /// - Throws: 測試日期建立失敗時丟出錯誤
    /// - Note: 日期以西曆行事曆由日期元件建立，與樣式內部的西曆行事曆採同一套規則，
    ///   不經 ISO 8601 字串解析，避免早期年份的曆法切換差異
    @Test(arguments: [
        YearCase(localeIdentifier: "zh_TW", year: 99, expected: "0099/06/15 12:00:00"),
        YearCase(localeIdentifier: "en_US", year: 99, expected: "0099/06/15 12:00:00"),
        YearCase(localeIdentifier: "zh_TW", year: 999, expected: "0999/06/15 12:00:00"),
        YearCase(localeIdentifier: "en_US", year: 999, expected: "0999/06/15 12:00:00"),
    ])
    func fullTimestamp_年份不足四位_補零到四位(scenario: YearCase) throws {
        // Given
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        let components = DateComponents(
            year: scenario.year,
            month: 6,
            day: 15,
            hour: 12
        )
        let date = try #require(calendar.date(from: components))
        let locale = Locale(identifier: scenario.localeIdentifier)

        // When
        let text = date.formatted(.fullTimestamp(timeZone: .gmt, locale: locale))

        // Then
        #expect(text == scenario.expected)
    }

    /// 驗證午夜顯示 00 時而非 24 時，且依注入時區換日與跨年，不依執行環境的時區
    ///
    /// - Parameter scenario: App 語言的 locale、時刻與預期文字
    /// - Throws: 測試日期解析或時區建立失敗時丟出錯誤
    @Test(arguments: [
        TimestampCase(
            localeIdentifier: "zh_TW",
            instant: "2026-04-25T16:00:00Z",
            expected: "2026/04/26 00:00:00"
        ),
        TimestampCase(
            localeIdentifier: "en_US",
            instant: "2026-04-25T16:00:00Z",
            expected: "2026/04/26 00:00:00"
        ),
        TimestampCase(
            localeIdentifier: "zh_TW",
            instant: "2026-04-26T15:59:59Z",
            expected: "2026/04/26 23:59:59"
        ),
        TimestampCase(
            localeIdentifier: "en_US",
            instant: "2026-04-26T15:59:59Z",
            expected: "2026/04/26 23:59:59"
        ),
        TimestampCase(
            localeIdentifier: "zh_TW",
            instant: "2026-12-31T16:00:00Z",
            expected: "2027/01/01 00:00:00"
        ),
        TimestampCase(
            localeIdentifier: "en_US",
            instant: "2026-12-31T16:00:00Z",
            expected: "2027/01/01 00:00:00"
        ),
    ])
    func fullTimestamp_午夜與跨日跨年_零時顯示00並依注入時區換日(scenario: TimestampCase) throws {
        // Given
        let timeZone = try #require(TimeZone(identifier: "Asia/Taipei"))
        let date = try Date(scenario.instant, strategy: .iso8601)
        let locale = Locale(identifier: scenario.localeIdentifier)

        // When
        let text = date.formatted(.fullTimestamp(timeZone: timeZone, locale: locale))

        // Then
        #expect(text == scenario.expected)
    }

    /// 驗證下午時間以二十四小時制顯示，英文也不帶 AM 或 PM
    ///
    /// - Parameter localeIdentifier: App 語言對應的 locale 識別字
    /// - Throws: 測試日期解析或時區建立失敗時丟出錯誤
    @Test(arguments: ["zh_TW", "en_US"])
    func fullTimestamp_下午時間_以二十四小時制顯示(localeIdentifier: String) throws {
        // Given
        let timeZone = try #require(TimeZone(identifier: "Asia/Taipei"))
        let date = try Date("2026-04-26T05:46:05Z", strategy: .iso8601)
        let locale = Locale(identifier: localeIdentifier)

        // When
        let text = date.formatted(.fullTimestamp(timeZone: timeZone, locale: locale))

        // Then
        #expect(text == "2026/04/26 13:46:05")
    }

    /// 驗證個位數的月、日、時、分、秒各補零到兩位
    ///
    /// - Parameter localeIdentifier: App 語言對應的 locale 識別字
    /// - Throws: 測試日期解析或時區建立失敗時丟出錯誤
    @Test(arguments: ["zh_TW", "en_US"])
    func fullTimestamp_個位數的月日時分秒_各補零到兩位(localeIdentifier: String) throws {
        // Given
        let timeZone = try #require(TimeZone(identifier: "Asia/Taipei"))
        let date = try Date("2026-01-05T01:02:03Z", strategy: .iso8601)
        let locale = Locale(identifier: localeIdentifier)

        // When
        let text = date.formatted(.fullTimestamp(timeZone: timeZone, locale: locale))

        // Then
        #expect(text == "2026/01/05 09:02:03")
    }
}

// MARK: - Nested Types

extension FullTimestampFormatStyleTests {

    /// 一個完整時間的測試案例：App 語言的 locale、時刻與預期文字
    struct TimestampCase: Sendable {

        /// App 語言對應的 locale 識別字
        let localeIdentifier: String

        /// 要格式化的時刻，ISO 8601 字串
        let instant: String

        /// 預期的完整時間文字
        let expected: String
    }

    /// 一個早期年份的測試案例：App 語言的 locale、西曆年份與預期文字
    struct YearCase: Sendable {

        /// App 語言對應的 locale 識別字
        let localeIdentifier: String

        /// 西曆年份
        let year: Int

        /// 預期的完整時間文字
        let expected: String
    }
}
