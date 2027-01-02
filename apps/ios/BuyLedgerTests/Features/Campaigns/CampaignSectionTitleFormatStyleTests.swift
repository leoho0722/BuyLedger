//
//  CampaignSectionTitleFormatStyleTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/11/25.
//

import Foundation
import Testing

@testable import BuyLedger

/// `CampaignSectionTitleFormatStyle` 的單元測試，涵蓋日、年月、年、月標題與注入時區的日期判定
struct CampaignSectionTitleFormatStyleTests {

    // spectra-scenario: campaign-management / Relative day titles follow the recorded date / titles against a recorded date
    /// 驗證日標題以 2026-05-12 為現在時：同一天為「今天」、前一天為「昨天」，同年其他日顯示月日與星期，跨年顯示年月日
    ///
    /// - Parameter scenario: 日標題所屬的日期與預期的標題文字，日期取當日中午避開時區換日
    /// - Throws: 測試日期解析失敗時丟出錯誤
    @Test(arguments: [
        DayTitleCase(day: "2026-05-12T12:00:00Z", expectedTitle: "今天"),
        DayTitleCase(day: "2026-05-11T12:00:00Z", expectedTitle: "昨天"),
        DayTitleCase(day: "2026-05-08T12:00:00Z", expectedTitle: "5月8日週五"),
        DayTitleCase(day: "2025-12-31T12:00:00Z", expectedTitle: "2025年12月31日"),
    ])
    func campaignSectionTitle_日標題相對現在不同_依相對日或日期格式化(scenario: DayTitleCase) throws {
        // Given
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        let now = try Date("2026-05-12T10:00:00Z", strategy: .iso8601)
        let locale = Locale(identifier: "zh-Hant")
        let style = CampaignSectionTitleFormatStyle.campaignSectionTitle(
            now: now,
            calendar: calendar,
            locale: locale
        )
        let date = try Date(scenario.day, strategy: .iso8601)

        // When
        let text = style.format(CampaignSectionTitle(kind: .day, date: date))

        // Then
        #expect(text == scenario.expectedTitle)
    }

    // spectra-scenario: campaign-management / Titles refresh when the app returns to the foreground / returning after midnight
    // spectra-scenario: campaign-management / Titles refresh when the day changes while the app stays in the foreground / midnight passes with the list on screen
    /// 驗證記錄的時間跨過午夜後，原本的今天改稱昨天，更早的日子顯示月日與星期
    ///
    /// - Parameter scenario: 跨午夜後記錄的時間、區段日期與預期的標題
    /// - Throws: 測試日期解析失敗時丟出錯誤
    @Test(arguments: [
        MidnightCase(
            recorded: "2026-05-13T00:30:00Z",
            day: "2026-05-12T00:00:00Z",
            expectedTitle: "昨天"
        ),
        MidnightCase(
            recorded: "2026-05-13T00:30:00Z",
            day: "2026-05-11T00:00:00Z",
            expectedTitle: "5月11日週一"
        ),
        MidnightCase(
            recorded: "2026-05-13T00:00:00Z",
            day: "2026-05-12T00:00:00Z",
            expectedTitle: "昨天"
        ),
    ])
    func campaignSectionTitle_記錄時間跨過午夜_依新的日期命名(scenario: MidnightCase) throws {
        // Given
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        let recorded = try Date(scenario.recorded, strategy: .iso8601)
        let style = CampaignSectionTitleFormatStyle.campaignSectionTitle(
            now: recorded,
            calendar: calendar,
            locale: Locale(identifier: "zh-Hant")
        )
        let date = try Date(scenario.day, strategy: .iso8601)

        // When
        let text = style.format(CampaignSectionTitle(kind: .day, date: date))

        // Then
        #expect(text == scenario.expectedTitle)
    }

    /// 驗證年月標題在正體中文下，以四位數年份接月份呈現
    ///
    /// - Throws: 測試日期解析失敗時丟出錯誤
    @Test
    func campaignSectionTitle_年月標題_顯示年與月() throws {
        // Given
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        let now = try Date("2026-05-12T10:00:00Z", strategy: .iso8601)
        let locale = Locale(identifier: "zh-Hant")
        let style = CampaignSectionTitleFormatStyle.campaignSectionTitle(
            now: now,
            calendar: calendar,
            locale: locale
        )
        let date = try Date("2026-05-15T12:00:00Z", strategy: .iso8601)

        // When
        let text = style.format(CampaignSectionTitle(kind: .yearMonth, date: date))

        // Then
        #expect(text == "2026年5月")
    }

    /// 驗證年標題在正體中文下，只呈現四位數年份與年字
    ///
    /// - Throws: 測試日期解析失敗時丟出錯誤
    @Test
    func campaignSectionTitle_年標題_只顯示年() throws {
        // Given
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        let now = try Date("2026-05-12T10:00:00Z", strategy: .iso8601)
        let locale = Locale(identifier: "zh-Hant")
        let style = CampaignSectionTitleFormatStyle.campaignSectionTitle(
            now: now,
            calendar: calendar,
            locale: locale
        )
        let date = try Date("2026-07-01T12:00:00Z", strategy: .iso8601)

        // When
        let text = style.format(CampaignSectionTitle(kind: .year, date: date))

        // Then
        #expect(text == "2026年")
    }

    /// 驗證月標題依傳入的語系顯示完整月份，正體中文使用數字，英文使用完整月份名稱
    ///
    /// - Parameter scenario: 呈現用語系的識別字串與預期的標題文字
    /// - Throws: 測試日期解析失敗時丟出錯誤
    @Test(arguments: [
        MonthTitleCase(localeIdentifier: "zh-Hant", expectedTitle: "5月"),
        MonthTitleCase(localeIdentifier: "en", expectedTitle: "May"),
    ])
    func campaignSectionTitle_月標題_依語系顯示完整月份(scenario: MonthTitleCase) throws {
        // Given
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        let now = try Date("2026-05-12T10:00:00Z", strategy: .iso8601)
        let locale = Locale(identifier: scenario.localeIdentifier)
        let style = CampaignSectionTitleFormatStyle.campaignSectionTitle(
            now: now,
            calendar: calendar,
            locale: locale
        )
        let date = try Date("2026-05-15T12:00:00Z", strategy: .iso8601)

        // When
        let text = style.format(CampaignSectionTitle(kind: .month, date: date))

        // Then
        #expect(text == scenario.expectedTitle)
    }

    // spectra-scenario: app-localization / Campaign month titles use the injected time zone
    /// 驗證月初午夜後半小時以注入時區仍屬當月，年月區段標題顯示該時區的年與月，不變成裝置時區的上個月
    ///
    /// - Throws: 時區或測試日期建立失敗時丟出錯誤
    @Test
    func campaignSectionTitle_年月區段_顯示注入時區的當年當月() throws {
        // Given
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: "Pacific/Kiritimati"))
        let components = DateComponents(
            year: 2026,
            month: 5,
            day: 1,
            hour: 0,
            minute: 30
        )
        let date = try #require(calendar.date(from: components))
        let locale = Locale(identifier: "zh-Hant")
        let style = CampaignSectionTitleFormatStyle.campaignSectionTitle(
            now: date,
            calendar: calendar,
            locale: locale
        )

        // When
        let title = style.format(CampaignSectionTitle(kind: .yearMonth, date: date))

        // Then
        #expect(title == "2026年5月")
    }

    /// 驗證月初午夜後半小時以注入時區仍屬當月，月區段標題顯示該月，不變成裝置時區的上個月
    ///
    /// - Throws: 時區或測試日期建立失敗時丟出錯誤
    @Test
    func campaignSectionTitle_月區段_顯示注入時區的當月() throws {
        // Given
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: "Pacific/Kiritimati"))
        let components = DateComponents(
            year: 2026,
            month: 5,
            day: 1,
            hour: 0,
            minute: 30
        )
        let date = try #require(calendar.date(from: components))
        let locale = Locale(identifier: "zh-Hant")
        let style = CampaignSectionTitleFormatStyle.campaignSectionTitle(
            now: date,
            calendar: calendar,
            locale: locale
        )

        // When
        let title = style.format(CampaignSectionTitle(kind: .month, date: date))

        // Then
        #expect(title == "5月")
    }
}

// MARK: - Nested Types

extension CampaignSectionTitleFormatStyleTests {

    /// 日標題測試的案例：日標題所屬的日期字串與預期的標題文字
    struct DayTitleCase: Sendable {

        /// 日標題所屬的日期字串，取當日中午避開時區換日
        let day: String

        /// 預期的標題文字
        let expectedTitle: String
    }

    /// 跨午夜測試的案例：跨午夜後記錄的時間、區段日期與預期的標題文字
    struct MidnightCase: Sendable {

        /// 清單在跨午夜後記錄的時間
        let recorded: String

        /// 日標題所屬那一天開始的時間
        let day: String

        /// 預期的標題文字
        let expectedTitle: String
    }

    /// 月標題測試的案例：呈現用 locale 的識別字串與預期的標題文字
    struct MonthTitleCase: Sendable {

        /// 呈現用 locale 的識別字串
        let localeIdentifier: String

        /// 預期的標題文字
        let expectedTitle: String
    }
}
