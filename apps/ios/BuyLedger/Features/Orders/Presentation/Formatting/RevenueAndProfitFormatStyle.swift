//
//  RevenueAndProfitFormatStyle.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/11/25.
//

import Foundation

/// 把訂單財務摘要轉成收款與獲利的朗讀文字，兩筆新台幣金額以空格連接，獲利帶正負號且零也加正號
struct RevenueAndProfitFormatStyle {

    // MARK: - Properties

    /// App 選定的語言對應的 `locale`，決定金額的呈現方式
    private let locale: Locale

    // MARK: - Init

    /// 建立收款與獲利格式，`locale` 由呼叫端傳入
    ///
    /// - Parameter locale: App 顯示語言對應的 `locale`
    init(locale: Locale) {
        self.locale = locale
    }
}

// MARK: - FormatStyle

extension RevenueAndProfitFormatStyle: FormatStyle {

    /// 把訂單財務摘要轉成收款與獲利的朗讀文字
    ///
    /// - Parameter value: 訂單財務摘要
    /// - Returns: 以空格分隔的收款與獲利，例如「NT$1,000 +NT$200」
    func format(_ value: OrderSummary) -> String {
        let revenue = value.revenue.formatted(.twd(locale: locale))
        let profit = value.profit.formatted(
            .twd(locale: locale).sign(strategy: .always(showZero: true))
        )
        return "\(revenue) \(profit)"
    }
}

// MARK: - Convenience

extension FormatStyle where Self == RevenueAndProfitFormatStyle {

    /// 建立收款與獲利的朗讀格式
    ///
    /// - Parameter locale: App 顯示語言對應的 `locale`
    /// - Returns: 使用指定 `locale` 的收款與獲利格式
    static func revenueAndProfit(locale: Locale) -> Self {
        Self(locale: locale)
    }
}
