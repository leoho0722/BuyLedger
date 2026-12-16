//
//  DaySectionTitleFormatStyleTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/11/25.
//

import Foundation
import Testing

@testable import BuyLedger

/// `DaySectionTitleFormatStyle` 的單元測試
struct DaySectionTitleFormatStyleTests {

    /// 驗證與現在同一天顯示「今天」、前一天顯示「昨天」，文字依 App 語言解析為中文或英文
    ///
    /// - Parameter scenario: App 語言的 locale、要格式化的日期與預期標題
    /// - Throws: 測試日期解析或行事曆建立失敗時丟出錯誤
    @Test(arguments: [
        TitleCase(localeIdentifier: "zh_TW", day: "2026-04-26T06:30:00Z", expected: "今天"),
        TitleCase(localeIdentifier: "zh_TW", day: "2026-04-25T06:30:00Z", expected: "昨天"),
        TitleCase(localeIdentifier: "en_US", day: "2026-04-26T06:30:00Z", expected: "Today"),
        TitleCase(localeIdentifier: "en_US", day: "2026-04-25T06:30:00Z", expected: "Yesterday"),
    ])
    func daySectionTitle_今天與昨天_依App語言顯示(scenario: TitleCase) throws {
        // Given
        let now = try Date("2026-04-26T06:30:00Z", strategy: .iso8601)
        let calendar = try makeCalendar(timeZoneIdentifier: "UTC")
        let day = try Date(scenario.day, strategy: .iso8601)
        let locale = Locale(identifier: scenario.localeIdentifier)

        // When
        let title = day.formatted(.daySectionTitle(now: now, calendar: calendar, locale: locale))

        // Then
        #expect(title == scenario.expected)
    }

    /// 驗證與現在同年的其他日顯示月日與星期，不帶年份，包含同年的一月一日
    ///
    /// - Parameter scenario: App 語言的 locale、要格式化的日期與預期標題
    /// - Throws: 測試日期解析或行事曆建立失敗時丟出錯誤
    @Test(arguments: [
        TitleCase(localeIdentifier: "zh_TW", day: "2026-05-08T12:00:00Z", expected: "5月8日週五"),
        TitleCase(localeIdentifier: "zh_TW", day: "2026-01-01T12:00:00Z", expected: "1月1日週四"),
    ])
    func daySectionTitle_同年的其他日_顯示月日與星期(scenario: TitleCase) throws {
        // Given
        let now = try Date("2026-05-12T10:00:00Z", strategy: .iso8601)
        let calendar = try makeCalendar(timeZoneIdentifier: "UTC")
        let day = try Date(scenario.day, strategy: .iso8601)
        let locale = Locale(identifier: scenario.localeIdentifier)

        // When
        let title = day.formatted(.daySectionTitle(now: now, calendar: calendar, locale: locale))

        // Then
        #expect(title == scenario.expected)
    }

    /// 驗證與現在不同年的日期顯示年月日，不顯示星期
    ///
    /// - Throws: 測試日期解析或行事曆建立失敗時丟出錯誤
    @Test
    func daySectionTitle_跨年的日期_顯示年月日() throws {
        // Given
        let now = try Date("2026-05-12T10:00:00Z", strategy: .iso8601)
        let calendar = try makeCalendar(timeZoneIdentifier: "UTC")
        let day = try Date("2025-12-31T12:00:00Z", strategy: .iso8601)
        let locale = Locale(identifier: "zh_TW")

        // When
        let title = day.formatted(.daySectionTitle(now: now, calendar: calendar, locale: locale))

        // Then
        #expect(title == "2025年12月31日")
    }

    /// 驗證現在是一月一日時，前一年十二月三十一日仍顯示「昨天」，更早的日期才顯示年月日
    ///
    /// - Parameter scenario: App 語言的 locale、要格式化的日期與預期標題
    /// - Throws: 測試日期解析或行事曆建立失敗時丟出錯誤
    @Test(arguments: [
        TitleCase(localeIdentifier: "zh_TW", day: "2025-12-31T12:00:00Z", expected: "昨天"),
        TitleCase(localeIdentifier: "zh_TW", day: "2025-12-30T12:00:00Z", expected: "2025年12月30日"),
    ])
    func daySectionTitle_現在是一月一日_前一年的日期依相對日或年月日顯示(scenario: TitleCase) throws {
        // Given
        let now = try Date("2026-01-01T10:00:00Z", strategy: .iso8601)
        let calendar = try makeCalendar(timeZoneIdentifier: "UTC")
        let day = try Date(scenario.day, strategy: .iso8601)
        let locale = Locale(identifier: scenario.localeIdentifier)

        // When
        let title = day.formatted(.daySectionTitle(now: now, calendar: calendar, locale: locale))

        // Then
        #expect(title == scenario.expected)
    }

    /// 驗證午夜後半小時以注入時區判定日期，與參照日同年時，日標題只顯示該日的月日與星期，不變成裝置時區的前一天
    ///
    /// - Throws: 時區或測試日期建立失敗時丟出錯誤
    @Test
    func daySectionTitle_注入時區午夜後半小時_顯示當天月日星期() throws {
        // Given
        let calendar = try makeCalendar(timeZoneIdentifier: "Pacific/Kiritimati")
        let components = DateComponents(
            year: 2026,
            month: 4,
            day: 26,
            hour: 0,
            minute: 30
        )
        let date = try #require(calendar.date(from: components))
        let referenceDate = try #require(calendar.date(byAdding: .day, value: 3, to: date))

        // When
        let title = date.formatted(
            .daySectionTitle(
                now: referenceDate,
                calendar: calendar,
                locale: Locale(identifier: "zh-Hant")
            )
        )

        // Then
        #expect(title == "4月26日週日")
    }

    /// 驗證日期與現在在注入時區是相差一天的兩天 (UTC 則是同一天) 時，依注入時區判定不是今天，顯示月日與星期
    ///
    /// - Throws: 測試日期解析或行事曆建立失敗時丟出錯誤
    @Test
    func daySectionTitle_注入時區下日期晚現在一天_依注入時區顯示月日星期() throws {
        // Given
        let now = try Date("2026-04-26T09:00:00Z", strategy: .iso8601)
        let calendar = try makeCalendar(timeZoneIdentifier: "Pacific/Kiritimati")
        let day = try Date("2026-04-26T11:00:00Z", strategy: .iso8601)
        let locale = Locale(identifier: "zh_TW")

        // When
        let title = day.formatted(.daySectionTitle(now: now, calendar: calendar, locale: locale))

        // Then
        #expect(title == "4月27日週一")
    }
}

// MARK: - Nested Types

extension DaySectionTitleFormatStyleTests {

    /// 一個日區段標題的測試案例：App 語言的 locale、要格式化的日期與預期標題
    struct TitleCase: Sendable {

        /// App 語言對應的 locale 識別字
        let localeIdentifier: String

        /// 要格式化的日期，ISO 8601 字串
        let day: String

        /// 預期的標題文字
        let expected: String
    }
}

// MARK: - Private Method

private extension DaySectionTitleFormatStyleTests {

    /// 建立指定時區的西曆行事曆
    ///
    /// - Parameter timeZoneIdentifier: 時區識別字，例如 `UTC`
    /// - Returns: 時區設為指定值的西曆行事曆
    /// - Throws: 時區識別字無效時由 `#require` 丟出錯誤
    func makeCalendar(timeZoneIdentifier: String) throws -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: timeZoneIdentifier))
        return calendar
    }
}
