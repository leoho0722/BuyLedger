//
//  SyntheticOrderRowValue.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerShared
import Foundation

#if DEBUG

/// 合成訂單清單的一列，內容和訂單清單實際顯示的相同
struct SyntheticOrderRowValue: Equatable, Identifiable, Sendable {

    // MARK: - Properties

    /// 訂單編號
    let id: String

    /// 客戶名稱
    let customerName: String

    /// 顯示在頭像上的姓名縮寫
    let customerInitials: String

    /// 商品摘要，每項商品一行
    let itemSummary: String

    /// 商品類別
    let category: String

    /// 訂單狀態；共用模組的值讀不懂時為 `nil`
    let status: OrderStatus?

    /// 實收金額；格式錯誤時為 `nil`
    let total: Decimal?

    /// 獲利；格式錯誤時為 `nil`
    let profit: Decimal?
}

// MARK: - Init

extension SyntheticOrderRowValue {

    /// 由共用模組的列建立，金額由呼叫端換算
    ///
    /// - Parameters:
    ///   - row: 共用模組的列
    ///   - status: 訂單狀態
    ///   - total: 實收金額
    ///   - profit: 獲利
    init(row: SyntheticOrderRow, status: OrderStatus?, total: Decimal?, profit: Decimal?) {
        self.init(
            id: row.id,
            customerName: row.customerName,
            customerInitials: row.customerInitials,
            itemSummary: row.itemSummary,
            category: row.category,
            status: status,
            total: total,
            profit: profit
        )
    }
}

// MARK: - Internal Method

extension SyntheticOrderRowValue {

    /// 實收金額的文字
    ///
    /// - Parameter locale: 顯示使用的語系
    /// - Returns: 新台幣金額；格式錯誤時是「—」
    func totalText(locale: Locale) -> String {
        OptionalPlaceholderFormatStyle(Decimal.FormatStyle.Currency.twd(locale: locale))
            .format(total)
    }

    /// 帶正負號的獲利文字
    ///
    /// - Parameter locale: 顯示使用的語系
    /// - Returns: 帶正負號的新台幣金額；格式錯誤時是「—」
    func profitText(locale: Locale) -> String {
        OptionalPlaceholderFormatStyle(
            Decimal.FormatStyle.Currency.twd(locale: locale)
                .sign(strategy: .always(showZero: true))
        )
        .format(profit)
    }
}

#endif
