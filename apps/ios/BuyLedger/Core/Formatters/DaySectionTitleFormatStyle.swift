//
//  DaySectionTitleFormatStyle.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/11/25.
//

import Foundation

/// 把日期轉成日區段標題：當天與前一天顯示相對日期，同年顯示月日與星期，跨年顯示年月日
struct DaySectionTitleFormatStyle {

    // MARK: - Properties

    /// 判斷「今天」「昨天」與同年的基準時間
    private let now: Date

    /// 用於日期比較與格式化的行事曆，包含時區
    private let calendar: Calendar

    /// App 選定的語言對應的 `locale`，決定相對日期的文字與日期格式
    private let locale: Locale

    // MARK: - Init

    /// 建立日區段標題格式，比較基準與環境設定都由呼叫端傳入
    ///
    /// - Parameters:
    ///   - now: 判斷「今天」「昨天」與同年的基準時間
    ///   - calendar: 用於日期比較與格式化的行事曆，包含時區
    ///   - locale: App 顯示語言對應的 `locale`
    init(now: Date, calendar: Calendar, locale: Locale) {
        self.now = now
        self.calendar = calendar
        self.locale = locale
    }
}

// MARK: - FormatStyle

extension DaySectionTitleFormatStyle: FormatStyle {

    /// 把日期轉成日區段標題，格式套用 `calendar` 與它的時區
    ///
    /// - Parameter value: 該區段所屬日期
    /// - Returns: 今天、昨天、同年的月日星期，或跨年的年月日
    func format(_ value: Date) -> String {
        let language = AppLanguage(locale: locale)
        if calendar.isDate(value, inSameDayAs: now) {
            return language.resolve(LocalizedStringResource("common.date.today"))
        }

        if let yesterday = calendar.date(byAdding: .day, value: -1, to: now),
           calendar.isDate(value, inSameDayAs: yesterday) {
            return language.resolve(LocalizedStringResource("common.date.yesterday"))
        }

        let isSameYear = calendar.component(.year, from: value)
            == calendar.component(.year, from: now)
        var style: Date.FormatStyle
        if isSameYear {
            style = .dateTime
                .month(.wide)
                .day(.defaultDigits)
                .weekday(.abbreviated)
                .locale(locale)
        } else {
            style = .dateTime
                .year()
                .month(.wide)
                .day(.defaultDigits)
                .locale(locale)
        }
        style.calendar = calendar
        style.timeZone = calendar.timeZone
        return value.formatted(style)
    }
}

// MARK: - Convenience

extension FormatStyle where Self == DaySectionTitleFormatStyle {

    /// 建立日區段標題格式
    ///
    /// - Parameters:
    ///   - now: 判斷「今天」「昨天」與同年的基準時間
    ///   - calendar: 用於日期比較與格式化的行事曆，包含時區
    ///   - locale: App 顯示語言對應的 `locale`
    /// - Returns: 使用指定基準時間、行事曆與 `locale` 的日區段標題格式
    static func daySectionTitle(now: Date, calendar: Calendar, locale: Locale) -> Self {
        Self(now: now, calendar: calendar, locale: locale)
    }
}
