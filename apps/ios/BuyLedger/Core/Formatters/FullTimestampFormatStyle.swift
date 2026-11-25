//
//  FullTimestampFormatStyle.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/11/25.
//

import Foundation

/// 把日期轉成固定西曆年月日與二十四小時制時分秒，例如「2026/04/26 14:30:00」
struct FullTimestampFormatStyle {

    // MARK: - Properties

    /// 判定日期所屬年月日與時分秒的時區
    private let timeZone: TimeZone

    /// App 選定的語言對應的 `locale`
    private let locale: Locale

    // MARK: - Init

    /// 建立完整時間格式，時區與 `locale` 由呼叫端傳入
    ///
    /// - Parameters:
    ///   - timeZone: 判定日期所屬年月日與時分秒的時區
    ///   - locale: App 顯示語言對應的 `locale`
    init(timeZone: TimeZone, locale: Locale) {
        self.timeZone = timeZone
        self.locale = locale
    }
}

// MARK: - FormatStyle

extension FullTimestampFormatStyle: FormatStyle {

    /// 把日期轉成 `yyyy/MM/dd HH:mm:ss`，曆法固定為西曆，不受 `locale` 帶的曆法影響
    ///
    /// - Parameter value: 要格式化的日期
    /// - Returns: 年份補零到四位、其餘欄位為兩位數的完整時間文字，例如 `2026/04/26 14:30:00`
    func format(_ value: Date) -> String {
        var gregorian = Calendar(identifier: .gregorian)
        gregorian.timeZone = timeZone
        let format: Date.FormatString = """
            \(year: .padded(4))/\(month: .twoDigits)/\(day: .twoDigits) \
            \(hour: .twoDigits(clock: .twentyFourHour, hourCycle: .zeroBased)):\
            \(minute: .twoDigits):\(second: .twoDigits)
            """
        return value.formatted(
            .verbatim(format, locale: locale, timeZone: timeZone, calendar: gregorian)
        )
    }
}

// MARK: - Convenience

extension FormatStyle where Self == FullTimestampFormatStyle {

    /// 建立完整時間格式
    ///
    /// - Parameters:
    ///   - timeZone: 判定日期所屬年月日與時分秒的時區
    ///   - locale: App 顯示語言對應的 `locale`
    /// - Returns: 使用指定時區與 `locale` 的完整時間格式
    static func fullTimestamp(timeZone: TimeZone, locale: Locale) -> Self {
        Self(timeZone: timeZone, locale: locale)
    }
}
