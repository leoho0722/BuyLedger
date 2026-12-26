//
//  MonthDayTimeFormatStyleTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import Foundation
import Testing

@testable import BuyLedger

/// `MonthDayTimeFormatStyle` 的單元測試
struct MonthDayTimeFormatStyleTests {

    /// 驗證月日與時分之間有空格、時間為二十四小時制，日期依注入的時區判定，兩種語言的文字相同
    ///
    /// - Parameter scenario: App 語言的 locale、時刻與預期文字
    /// - Throws: 測試日期解析或時區建立失敗時丟出錯誤
    @Test(arguments: [
        TimeCase(
            localeIdentifier: "zh_TW",
            instant: "2026-04-26T06:05:00Z",
            expected: "4/26 14:05"
        ),
        TimeCase(
            localeIdentifier: "en_US",
            instant: "2026-04-26T06:05:00Z",
            expected: "4/26 14:05"
        ),
        TimeCase(
            localeIdentifier: "zh_TW",
            instant: "2025-12-31T16:00:00Z",
            expected: "1/1 00:00"
        ),
        TimeCase(
            localeIdentifier: "en_US",
            instant: "2025-12-31T16:00:00Z",
            expected: "1/1 00:00"
        ),
        TimeCase(
            localeIdentifier: "zh_TW@calendar=roc",
            instant: "2026-04-26T00:08:00Z",
            expected: "4/26 08:08"
        ),
    ])
    func monthDayTime_不同語言與時刻_月日與二十四小時制時分以空格分開(scenario: TimeCase) throws {
        // Given
        let timeZone = try #require(TimeZone(identifier: "Asia/Taipei"))
        let date = try Date(scenario.instant, strategy: .iso8601)
        let locale = Locale(identifier: scenario.localeIdentifier)

        // When
        let text = date.formatted(.monthDayTime(timeZone: timeZone, locale: locale))

        // Then
        #expect(text == scenario.expected)
    }
}

// MARK: - Nested Types

extension MonthDayTimeFormatStyleTests {

    /// 一個月日與時分的測試案例：App 語言的 locale、時刻與預期文字
    struct TimeCase: Sendable {

        /// App 語言對應的 locale 識別字
        let localeIdentifier: String

        /// 要格式化的時刻，ISO 8601 字串
        let instant: String

        /// 預期的文字
        let expected: String
    }
}
