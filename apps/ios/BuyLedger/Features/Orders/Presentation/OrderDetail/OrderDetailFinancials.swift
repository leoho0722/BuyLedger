//
//  OrderDetailFinancials.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedPresentation
import Foundation

/// 訂單詳情的獲利與收款摘要，金額的單位是新台幣
struct OrderDetailFinancials: Equatable, Sendable {

    // MARK: - Properties

    /// 實際收款，共用模組交出的字串讀不懂時為 `nil`
    let revenue: Decimal?

    /// 總成本，共用模組交出的字串讀不懂時為 `nil`
    let totalCost: Decimal?

    /// 費用合計，共用模組交出的字串讀不懂時為 `nil`
    let fees: Decimal?

    /// 獲利，共用模組交出的字串讀不懂時為 `nil`
    let profit: Decimal?

    /// 獲利是否小於 0
    let isProfitNegative: Bool

    /// 獲利占收款的比例 (0.5 是 50%)，收款不大於 0 或讀不懂時為 `nil`
    let margin: Decimal?
}

// MARK: - Init

extension OrderDetailFinancials {

    /// 由共用模組的摘要建立
    ///
    /// - Parameters:
    ///   - financials: 共用模組的獲利與收款摘要
    ///   - reader: 讀取以字串交出的數值
    @MainActor
    init(
        _ financials: SharedPresentation.orderdetail.OrderDetailFinancials,
        reader: SharedFieldReader
    ) {
        self.init(
            revenue: reader.decimal(financials.revenue, field: "financials.revenue"),
            totalCost: reader.decimal(financials.totalCost, field: "financials.totalCost"),
            fees: reader.decimal(financials.fees, field: "financials.fees"),
            profit: reader.decimal(financials.profit, field: "financials.profit"),
            isProfitNegative: financials.isProfitNegative,
            margin: reader.decimal(financials.margin, field: "financials.margin")
        )
    }
}
