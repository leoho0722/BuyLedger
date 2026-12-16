//
//  OrderMarginFormatStyle.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/11/25.
//

import Foundation

/// 把訂單財務摘要轉成毛利率文字：收款大於 0 時為一位小數的百分比，否則為「—」
struct OrderMarginFormatStyle {

    // MARK: - Properties

    /// App 選定的語言對應的 `locale`，決定百分比的呈現方式
    private let locale: Locale

    // MARK: - Init

    /// 建立毛利率格式，`locale` 由呼叫端傳入
    ///
    /// - Parameter locale: App 顯示語言對應的 `locale`
    init(locale: Locale) {
        self.locale = locale
    }
}

// MARK: - FormatStyle

extension OrderMarginFormatStyle: FormatStyle {

    /// 把訂單財務摘要轉成毛利率文字
    ///
    /// - Parameter value: 訂單財務摘要
    /// - Returns: 一位小數的毛利率百分比；收款非正數時為「—」
    func format(_ value: OrderSummary) -> String {
        guard value.revenue > 0 else {
            return "—"
        }
        return value.margin.formatted(.percent.precision(.fractionLength(1)).locale(locale))
    }
}

// MARK: - Convenience

extension FormatStyle where Self == OrderMarginFormatStyle {

    /// 建立訂單毛利率格式
    ///
    /// - Parameter locale: App 顯示語言對應的 `locale`
    /// - Returns: 使用指定 `locale` 的毛利率格式
    static func orderMargin(locale: Locale) -> Self {
        Self(locale: locale)
    }
}
