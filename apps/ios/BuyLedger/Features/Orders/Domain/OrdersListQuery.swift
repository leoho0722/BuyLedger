//
//  OrdersListQuery.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/10/9.
//

import Foundation

/// 合併主檔與訂單已使用的商品類別與付款方式，供清單與篩選面板共用
enum OrdersListQuery {

}

// MARK: - Internal Method

extension OrdersListQuery {

    /// 合併主檔與訂單的商品類別，主檔類別原樣保留，訂單類別去除前後空白與換行並略過空字串
    ///
    /// - Parameters:
    ///   - orders: 訂單快照
    ///   - catalog: 主檔目錄
    /// - Returns: 去重後未排序的類別集合
    static func mergedCategories(orders: [LedgerOrder], catalog: LookupCatalog) -> Set<String> {
        let fromOrders = orders
            .flatMap(\.categories)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        var merged = Set(catalog.categories)
        merged.formUnion(fromOrders)
        return merged
    }

    /// 合併主檔與訂單的付款方式，保留主檔旗標
    ///
    /// - Parameters:
    ///   - orders: 訂單快照
    ///   - catalog: 主檔目錄
    /// - Returns: 依名稱排序的付款方式
    static func availablePaymentMethods(
        orders: [LedgerOrder],
        catalog: LookupCatalog
    ) -> [PaymentMethodInfo] {
        var byName: [String: PaymentMethodInfo] = [:]
        for info in catalog.paymentMethods {
            byName[info.name] = info
        }
        for order in orders {
            let trimmed = order.paymentMethod.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty, byName[trimmed] == nil else {
                continue
            }
            byName[trimmed] = PaymentMethodInfo.withoutFlags(name: trimmed)
        }
        return byName.values
            .sorted { lhs, rhs in
                lhs.name.localizedStandardCompare(rhs.name) == .orderedAscending
            }
    }
}
