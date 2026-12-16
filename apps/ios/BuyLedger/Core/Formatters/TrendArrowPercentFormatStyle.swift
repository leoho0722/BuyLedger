//
//  TrendArrowPercentFormatStyle.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/11/25.
//

import Foundation

/// 將變化比值顯示為方向箭頭與一位小數的百分比
struct TrendArrowPercentFormatStyle {

    // MARK: - Properties

    /// 百分比格式使用的地區設定
    private let locale: Locale

    // MARK: - Init

    /// 建立指定地區設定的箭頭百分比樣式
    ///
    /// - Parameter locale: 用於呈現百分比的地區設定
    init(locale: Locale) {
        self.locale = locale
    }
}

// MARK: - FormatStyle

extension TrendArrowPercentFormatStyle: FormatStyle {

    /// 依變化方向選擇箭頭，並以一位小數顯示變化幅度
    ///
    /// - Parameter value: 相對上期的變化比值，零歸為上升
    /// - Returns: 箭頭、半形空格與絕對值百分比，例如「↓ 12.3%」
    func format(_ value: Decimal) -> String {
        let arrow = value >= 0 ? "↑" : "↓"
        let magnitude = value < 0 ? -value : value
        let percent = magnitude.formatted(.percent.precision(.fractionLength(1)).locale(locale))
        return "\(arrow) \(percent)"
    }
}

// MARK: - Convenience

extension FormatStyle where Self == TrendArrowPercentFormatStyle {

    /// 建立在百分比前顯示變化方向的樣式
    ///
    /// - Parameter locale: 用於呈現百分比的地區設定
    /// - Returns: 使用指定地區設定的箭頭百分比樣式
    static func trendArrowPercent(locale: Locale) -> Self {
        Self(locale: locale)
    }
}
