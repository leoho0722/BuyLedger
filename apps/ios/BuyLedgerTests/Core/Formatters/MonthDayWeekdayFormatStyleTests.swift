//
//  MonthDayWeekdayFormatStyleTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/11/25.
//

import Foundation
import Testing

@testable import BuyLedger

/// `MonthDayWeekdayFormatStyle` 的單元測試
struct MonthDayWeekdayFormatStyleTests {

    /// 驗證月日與星期以空格連接，依 App 語言呈現，例如英文為「Mar 1 Sun」
    ///
    /// - Parameter scenario: App 語言的 locale、要格式化的日期與預期文字
    /// - Throws: 測試日期解析或行事曆建立失敗時丟出錯誤
    @Test(arguments: [
        DateCase(localeIdentifier: "zh_TW", day: "2026-03-01T12:00:00Z", expected: "3月1日 週日"),
        DateCase(localeIdentifier: "en_US", day: "2026-03-01T12:00:00Z", expected: "Mar 1 Sun"),
    ])
    func monthDayWeekday_各語言的一般日期_月日與星期以空格連接(scenario: DateCase) throws {
        // Given
        let calendar = try makeCalendar(timeZoneIdentifier: "UTC")
        let day = try Date(scenario.day, strategy: .iso8601)
        let locale = Locale(identifier: scenario.localeIdentifier)

        // When
        let text = day.formatted(.monthDayWeekday(calendar: calendar, locale: locale))

        // Then
        #expect(text == scenario.expected)
    }

    /// 驗證年底最後一天顯示十二月三十一日與星期三，日期為兩位數不補零
    ///
    /// - Parameter scenario: App 語言的 locale、要格式化的日期與預期文字
    /// - Throws: 測試日期解析或行事曆建立失敗時丟出錯誤
    @Test(arguments: [
        DateCase(localeIdentifier: "zh_TW", day: "2025-12-31T12:00:00Z", expected: "12月31日 週三"),
        DateCase(localeIdentifier: "en_US", day: "2025-12-31T12:00:00Z", expected: "Dec 31 Wed"),
    ])
    func monthDayWeekday_年底最後一天_顯示十二月三十一日與星期三(scenario: DateCase) throws {
        // Given
        let calendar = try makeCalendar(timeZoneIdentifier: "UTC")
        let day = try Date(scenario.day, strategy: .iso8601)
        let locale = Locale(identifier: scenario.localeIdentifier)

        // When
        let text = day.formatted(.monthDayWeekday(calendar: calendar, locale: locale))

        // Then
        #expect(text == scenario.expected)
    }

    /// 驗證同一個時刻在不同時區的行事曆下，依注入行事曆的時區換日，不依裝置時區
    ///
    /// - Parameter scenario: 行事曆的時區與預期文字
    /// - Throws: 測試日期解析或行事曆建立失敗時丟出錯誤
    @Test(arguments: [
        TimeZoneCase(timeZoneIdentifier: "Pacific/Kiritimati", expected: "Mar 2 Mon"),
        TimeZoneCase(timeZoneIdentifier: "Pacific/Pago_Pago", expected: "Mar 1 Sun"),
    ])
    func monthDayWeekday_同一時刻在不同時區_依注入行事曆的時區換日(scenario: TimeZoneCase) throws {
        // Given
        let calendar = try makeCalendar(timeZoneIdentifier: scenario.timeZoneIdentifier)
        let day = try Date("2026-03-01T23:30:00Z", strategy: .iso8601)
        let locale = Locale(identifier: "en_US")

        // When
        let text = day.formatted(.monthDayWeekday(calendar: calendar, locale: locale))

        // Then
        #expect(text == scenario.expected)
    }
}

// MARK: - Nested Types

extension MonthDayWeekdayFormatStyleTests {

    /// 一個月日與星期的測試案例：App 語言的 locale、要格式化的日期與預期文字
    struct DateCase: Sendable {

        /// App 語言對應的 locale 識別字
        let localeIdentifier: String

        /// 要格式化的日期，ISO 8601 字串
        let day: String

        /// 預期的月日與星期文字
        let expected: String
    }

    /// 一個時區的測試案例：行事曆的時區與預期文字
    struct TimeZoneCase: Sendable {

        /// 行事曆使用的時區識別字
        let timeZoneIdentifier: String

        /// 預期的月日與星期文字
        let expected: String
    }
}

// MARK: - Private Method

private extension MonthDayWeekdayFormatStyleTests {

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
