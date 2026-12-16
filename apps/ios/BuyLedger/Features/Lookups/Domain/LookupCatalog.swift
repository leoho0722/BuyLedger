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
    var orderSources: [String] {
        orderSourceInfos.map(\.name)
    }
}

// MARK: - Internal Method

extension LookupCatalog {

    /// 讀取指定種類目前的名稱清單
    ///
    /// - Parameter kind: 主檔種類
    /// - Returns: 名稱陣列
    func names(for kind: LookupKind) -> [String] {
        switch kind {
        case .orderSource:
            orderSources

        case .category:
            categories

        case .paymentMethod:
            paymentMethods.map(\.name)

        case .reconciliationStatus:
            reconciliationStatuses
        }
    }

    /// 依名稱讀取第一筆付款方式的分類旗標；找不到時回傳沒有旗標
    ///
    /// - Parameter name: 要查詢的付款方式名稱
    /// - Returns: 第一筆同名付款方式的旗標，或沒有旗標
    func paymentMethodFlags(named name: String) -> PaymentMethodFlags {
        paymentMethods.first { $0.name == name }?.currentFlags ?? .none
    }

    /// 用另一份目錄替換指定種類的清單，其他種類保持不變
    ///
    /// - Parameters:
    ///   - kind: 要替換的目錄種類
    ///   - catalog: 提供新清單的目錄
    mutating func replaceItems(of kind: LookupCatalogKind, from catalog: LookupCatalog) {
        switch kind {
        case .orderSource:
            orderSourceInfos = catalog.orderSourceInfos

        case .category:
            categories = catalog.categories

        case .paymentMethod:
            paymentMethods = catalog.paymentMethods

        case .reconciliationStatus:
            reconciliationStatuses = catalog.reconciliationStatuses

        case .feeItem:
            feeItems = catalog.feeItems
        }
    }
}
