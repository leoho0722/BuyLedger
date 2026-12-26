//
//  RevenueAndProfitFormatStyle.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/11/25.
//

import Foundation

/// 把一筆訂單的收款與獲利轉成朗讀文字，兩筆新台幣金額以空格連接，獲利帶正負號且零也加正號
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

// MARK: - Nested Types

extension RevenueAndProfitFormatStyle {

    /// 一筆訂單的收款與獲利，單位為新台幣
    struct Amounts: Equatable, Sendable {

        /// 實際收款，來源讀不懂時為 `nil`
        let revenue: Decimal?

        /// 獲利，來源讀不懂時為 `nil`
        let profit: Decimal?
    }
}

// MARK: - FormatStyle

extension RevenueAndProfitFormatStyle: FormatStyle {

    /// 把收款與獲利轉成朗讀文字，沒有金額的一項顯示「—」
    ///
    /// - Parameter value: 收款與獲利
    /// - Returns: 以空格分隔的收款與獲利，例如「NT$1,000 +NT$200」
    func format(_ value: Amounts) -> String {
        let revenue = OptionalPlaceholderFormatStyle(.twd(locale: locale)).format(value.revenue)
        let profit = OptionalPlaceholderFormatStyle(
            .twd(locale: locale).sign(strategy: .always(showZero: true))
        )
        .format(value.profit)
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
