//
//  CampaignSectionTitleFormatStyle.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/11/25.
//

import Foundation

/// 把開團列表的區段標題內容轉成文字：日標題依現在顯示相對日期，其餘顯示年月、年或月
struct CampaignSectionTitleFormatStyle {

    // MARK: - Properties

    /// 判斷「今天」「昨天」的基準時間，列表出現時記錄的現在時間
    private let now: Date

    /// 用於日期比較與格式化的行事曆，包含時區
    private let calendar: Calendar

    /// App 選定的語言對應的 `locale`
    private let locale: Locale

    // MARK: - Init

    /// 建立區段標題格式，基準時間與環境設定都由呼叫端傳入
    ///
    /// - Parameters:
    ///   - now: 判斷「今天」「昨天」的基準時間
    ///   - calendar: 用於日期比較與格式化的行事曆，包含時區
    ///   - locale: App 顯示語言對應的 `locale`
    init(now: Date, calendar: Calendar, locale: Locale) {
        self.now = now
        self.calendar = calendar
        self.locale = locale
    }
}

// MARK: - FormatStyle

extension CampaignSectionTitleFormatStyle: FormatStyle {

    /// 把標題內容轉成文字，年月、年、月的格式套用 `calendar` 與它的時區
    ///
    /// - Parameter value: 區段或子群組的標題內容
    /// - Returns: 日標題在現在當天與前一天為「今天」「昨天」，其餘依 `locale` 格式化
    func format(_ value: CampaignSectionTitle) -> String {
        let date: Date
        var style: Date.FormatStyle
        switch value {
        case .day(let day):
            return day.formatted(.daySectionTitle(now: now, calendar: calendar, locale: locale))

        case .yearMonth(let yearMonth):
            date = yearMonth
            style = .dateTime.year().month().locale(locale)

        case .year(let year):
            date = year
            style = .dateTime.year().locale(locale)

        case .month(let month):
            date = month
            style = .dateTime.month(.wide).locale(locale)
        }
        style.calendar = calendar
        style.timeZone = calendar.timeZone
        return date.formatted(style)
    }
}

// MARK: - Convenience

extension FormatStyle where Self == CampaignSectionTitleFormatStyle {

    /// 建立開團列表的區段標題格式
    ///
    /// - Parameters:
    ///   - now: 判斷「今天」「昨天」的基準時間
    ///   - calendar: 用於日期比較與格式化的行事曆，包含時區
    ///   - locale: App 顯示語言對應的 `locale`
    /// - Returns: 使用指定基準時間、行事曆與 `locale` 的區段標題格式
    static func campaignSectionTitle(now: Date, calendar: Calendar, locale: Locale) -> Self {
        Self(now: now, calendar: calendar, locale: locale)
    }
}
