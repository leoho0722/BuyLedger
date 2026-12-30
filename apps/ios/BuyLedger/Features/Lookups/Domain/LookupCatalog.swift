//
//  LookupCatalog.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/8/1.
//

import Foundation

/// 五種主檔 (訂單來源、商品類別、付款方式、對帳狀態、費用項目) 的單一來源
struct LookupCatalog: Equatable, Sendable {

    // MARK: - Properties

    /// 訂單來源清單 (已排序)，含各來源的費用與接受的付款方式
    var orderSourceInfos: [OrderSourceInfo] = []

    /// 商品類別清單 (已排序)
    var categories: [String] = []

    /// 付款方式清單 (已排序，含各自旗標)
    var paymentMethods: [PaymentMethodInfo] = []

    /// 對帳狀態清單 (已排序)
    var reconciliationStatuses: [String] = []

    /// 費用項目清單 (已依名稱排序)
    var feeItems: [FeeItemInfo] = []
}

// MARK: - Computed Properties

extension LookupCatalog {

    /// 訂單來源名稱清單 (已排序)，由 `orderSourceInfos` 衍生，不提供會丟掉設定的 setter
    var orderSourceNames: [String] {
        orderSourceInfos.map(\.name)
    }
}
