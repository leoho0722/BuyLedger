//
//  OrderDateSectionTitleFormatStyle.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import Foundation

/// 把訂單日期區段的標題內容轉成文字：相對日期顯示「今天」「昨天」，同年顯示月日與星期，其他年份顯示年月日
struct OrderDateSectionTitleFormatStyle {

    // MARK: - Properties

    /// 分組採用的時區；系統不認得時為 `nil`
    private let timeZone: TimeZone?

    /// App 選定的語言對應的 `locale`
    private let locale: Locale

    // MARK: - Init

    /// 建立日期區段標題格式，環境設定由呼叫端傳入
    ///
    /// - Parameters:
    ///   - timeZone: 分組採用的時區；系統不認得時為 `nil`
    ///   - locale: App 顯示語言對應的 `locale`
    init(timeZone: TimeZone?, locale: Locale) {
        self.timeZone = timeZone
        self.locale = locale
    }
}

// MARK: - FormatStyle

extension OrderDateSectionTitleFormatStyle: FormatStyle {

    /// 把標題內容轉成文字，日期一律以西曆與分組採用的時區顯示
    ///
    /// - Parameter value: 區段標題的內容
    /// - Returns: 標題文字；沒有時區可以換算日期時為「—」
    func format(_ value: OrderDateSectionTitle) -> String {
        let language = AppLanguage(locale: locale)
        switch value {
        case .today:
            return language.resolve(LocalizedStringResource("common.date.today"))

        case .yesterday:
            return language.resolve(LocalizedStringResource("common.date.yesterday"))

        case .sameYear(let day):
            return format(
                day,
                style: .dateTime
                    .month(.wide)
                    .day(.defaultDigits)
                    .weekday(.abbreviated)
                    .locale(locale)
            )

        case .otherYear(let day):
            return format(
                day,
                style: .dateTime.year().month(.wide).day(.defaultDigits).locale(locale)
            )
        }
    }
}

// MARK: - Private Method

private extension OrderDateSectionTitleFormatStyle {

    /// 以分組採用的時區顯示日期
    ///
    /// - Parameters:
    ///   - day: 當天的起始時刻
    ///   - style: 要顯示的日期欄位與 `locale`
    /// - Returns: 日期文字；沒有時區時為「—」
    func format(_ day: Date, style: Date.FormatStyle) -> String {
        guard let timeZone else {
            return "—"
        }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        var style = style
        style.calendar = calendar
        style.timeZone = timeZone
        return day.formatted(style)
    }
}

// MARK: - Convenience

extension FormatStyle where Self == OrderDateSectionTitleFormatStyle {

    /// 建立訂單日期區段的標題格式
    ///
    /// - Parameters:
    ///   - timeZone: 分組採用的時區；系統不認得時為 `nil`
    ///   - locale: App 顯示語言對應的 `locale`
    /// - Returns: 使用指定時區與 `locale` 的標題格式
    static func orderDateSectionTitle(timeZone: TimeZone?, locale: Locale) -> Self {
        Self(timeZone: timeZone, locale: locale)
    }
}
