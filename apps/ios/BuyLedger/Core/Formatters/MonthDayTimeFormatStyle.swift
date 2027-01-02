//
//  MonthDayTimeFormatStyle.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import Foundation

/// 把日期轉成西曆月日與二十四小時制時分，兩者以空格連接，例如「4/26 14:30」
struct MonthDayTimeFormatStyle {

    // MARK: - Properties

    /// 判定日期所屬月日與時分的時區
    private let timeZone: TimeZone

    /// App 選定的語言對應的 `locale`
    private let locale: Locale

    // MARK: - Init

    /// 建立月日與時分格式，時區與 `locale` 由呼叫端傳入
    ///
    /// - Parameters:
    ///   - timeZone: 判定日期所屬月日與時分的時區
    ///   - locale: App 顯示語言對應的 `locale`
    init(timeZone: TimeZone, locale: Locale) {
        self.timeZone = timeZone
        self.locale = locale
    }
}

// MARK: - FormatStyle

extension MonthDayTimeFormatStyle: FormatStyle {

    /// 把日期轉成 `M/d HH:mm`，曆法固定為西曆，不受 `locale` 帶的曆法影響
    ///
    /// - Parameter value: 要格式化的日期
    /// - Returns: 月日不補零、時分為兩位數的文字，例如 `4/26 14:30`
    func format(_ value: Date) -> String {
        var gregorian = Calendar(identifier: .gregorian)
        gregorian.timeZone = timeZone
        let format: Date.FormatString = """
            \(month: .defaultDigits)/\(day: .defaultDigits) \
            \(hour: .twoDigits(clock: .twentyFourHour, hourCycle: .zeroBased)):\
            \(minute: .twoDigits)
            """
        return value.formatted(
            .verbatim(format, locale: locale, timeZone: timeZone, calendar: gregorian)
        )
    }
}

// MARK: - Convenience

extension FormatStyle where Self == MonthDayTimeFormatStyle {

    /// 建立月日與時分格式
    ///
    /// - Parameters:
    ///   - timeZone: 判定日期所屬月日與時分的時區
    ///   - locale: App 顯示語言對應的 `locale`
    /// - Returns: 使用指定時區與 `locale` 的月日與時分格式
    static func monthDayTime(timeZone: TimeZone, locale: Locale) -> Self {
        Self(timeZone: timeZone, locale: locale)
    }
}
