//
//  OrderDetailCostBreakdown.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedPresentation
import Foundation

/// 訂單詳情的成本拆解，金額的單位是新台幣
struct OrderDetailCostBreakdown: Equatable, Sendable {

    // MARK: - Properties

    /// 總成本，共用模組交出的字串讀不懂時為 `nil`
    let totalCost: Decimal?

    /// 金額大於 0 的成本項目，固定項目在前、費用項目依名稱排列
    let components: [OrderDetailCostComponent]
}

// MARK: - Init

extension OrderDetailCostBreakdown {

    /// 由共用模組的成本拆解建立
    ///
    /// - Parameters:
    ///   - breakdown: 共用模組的成本拆解
    ///   - reader: 讀取以字串交出的數值
    @MainActor
    init(
        _ breakdown: SharedPresentation.orderdetail.OrderDetailCostBreakdown,
        reader: SharedFieldReader
    ) {
        self.init(
            totalCost: reader.decimal(breakdown.totalCost, field: "costBreakdown.totalCost"),
            components: breakdown.components.map {
                OrderDetailCostComponent($0, reader: reader)
            }
        )
    }
}
