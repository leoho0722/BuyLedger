//
//  MonthOverMonthFormatStyle.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/11/25.
//

import Foundation

/// 將相對上月的變化顯示為百分比或百分點，缺少比值時顯示「— MoM」
struct MonthOverMonthFormatStyle {

    // MARK: - Properties

    /// 變化比值的呈現方式
    private let mode: Mode

    /// 百分比與百分點格式使用的地區設定
    private let locale: Locale

    // MARK: - Init

    /// 建立指定呈現方式與地區設定的月比較樣式
    ///
    /// - Parameters:
    ///   - mode: 百分比或百分點的呈現方式
    ///   - locale: 用於呈現數字的地區設定
    init(_ mode: Mode, locale: Locale) {
        self.mode = mode
        self.locale = locale
    }
}

// MARK: - Nested Types

extension MonthOverMonthFormatStyle {

    /// 月變化比值的顯示方式
    enum Mode: Codable, Hashable {

        /// 顯示方向箭頭及絕對值百分比
        case arrowPercent

        /// 顯示帶正負號的百分比，零也加正號
        case signedPercent

        /// 顯示帶正負號的百分點，零也加正號
        case signedPoints
    }
}

// MARK: - FormatStyle

extension MonthOverMonthFormatStyle: FormatStyle {

    /// 依模式將比值轉為一位小數的百分比或百分點，再加上 MoM
    ///
    /// - Parameter value: 相對上月的變化比值，沒有上月資料時為 `nil`
    /// - Returns: 帶 MoM 的比較文字，缺少比值時為「— MoM」
    func format(_ value: Decimal?) -> String {
        guard let value else {
            return "— MoM"
        }

        let prefix = value >= 0 ? "+" : ""
        let formatted: String

        switch mode {
        case .arrowPercent:
            formatted = value.formatted(.trendArrowPercent(locale: locale))

        case .signedPercent:
            let percent = value.formatted(.percent.precision(.fractionLength(1)).locale(locale))
            formatted = "\(prefix)\(percent)"

        case .signedPoints:
            let percentagePoints = value * 100
            let points = percentagePoints.formatted(
                .number.precision(.fractionLength(1)).locale(locale)
            )
            formatted = "\(prefix)\(points) pt"
        }

        return "\(formatted) MoM"
    }
}

// MARK: - Convenience

extension FormatStyle where Self == MonthOverMonthFormatStyle {

    /// 建立顯示上月比較結果的樣式
    ///
    /// - Parameters:
    ///   - mode: 百分比或百分點的呈現方式
    ///   - locale: 用於呈現數字的地區設定
    /// - Returns: 使用指定模式與地區設定的月比較樣式
    static func monthOverMonth(_ mode: MonthOverMonthFormatStyle.Mode, locale: Locale) -> Self {
        Self(mode, locale: locale)
    }
}
