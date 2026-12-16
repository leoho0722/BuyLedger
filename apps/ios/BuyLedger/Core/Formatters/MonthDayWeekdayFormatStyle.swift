//
//  MonthDayWeekdayFormatStyle.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/11/25.
//

import Foundation

/// 把日期轉成月日與星期，兩者以空格連接，例如「Mar 1 Sun」
struct MonthDayWeekdayFormatStyle {

    // MARK: - Properties

    /// 用於格式化的行事曆，日期所屬的日子與星期依它的時區判定
    private let calendar: Calendar

    /// App 選定的語言對應的 `locale`
    private let locale: Locale

    // MARK: - Init

    /// 建立月日與星期格式，行事曆與 `locale` 由呼叫端傳入
    ///
    /// - Parameters:
    ///   - calendar: 用於格式化的行事曆，包含時區
    ///   - locale: App 顯示語言對應的 `locale`
    init(calendar: Calendar, locale: Locale) {
        self.calendar = calendar
        self.locale = locale
    }
}

// MARK: - FormatStyle

extension MonthDayWeekdayFormatStyle: FormatStyle {

    /// 把日期轉成縮寫的月日與縮寫的星期，格式套用 `calendar` 與它的時區
    ///
    /// - Parameter value: 要格式化的日期
    /// - Returns: 月日與星期以空格連接的字串，例如「Mar 1 Sun」
    func format(_ value: Date) -> String {
        var monthDayStyle: Date.FormatStyle = .dateTime
            .month(.abbreviated)
            .day()
            .locale(locale)
        monthDayStyle.calendar = calendar
        monthDayStyle.timeZone = calendar.timeZone
        var weekdayStyle: Date.FormatStyle = .dateTime
            .weekday(.abbreviated)
            .locale(locale)
        weekdayStyle.calendar = calendar
        weekdayStyle.timeZone = calendar.timeZone
        return "\(value.formatted(monthDayStyle)) \(value.formatted(weekdayStyle))"
    }
}

// MARK: - Convenience

extension FormatStyle where Self == MonthDayWeekdayFormatStyle {

    /// 建立月日與星期格式
    ///
    /// - Parameters:
    ///   - calendar: 用於格式化的行事曆，包含時區
    ///   - locale: App 顯示語言對應的 `locale`
    /// - Returns: 使用指定行事曆與 `locale` 的月日與星期格式
    static func monthDayWeekday(calendar: Calendar, locale: Locale) -> Self {
        Self(calendar: calendar, locale: locale)
    }
}
