//
//  OrderEditOptions.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/10/7.
//

import BuyLedgerSharedCoreModel
import BuyLedgerSharedPresentation
import Foundation

/// 訂單表單各選擇器目前可以選的項目，已依顯示順序排好
struct OrderEditOptions: Equatable, Sendable {

    // MARK: - Properties

    /// 訂單來源名稱
    var orderSources: [String]

    /// 商品類別名稱
    var categories: [String]

    /// 目前訂單來源接受的付款方式名稱
    var paymentMethods: [String]

    /// 對帳狀態名稱
    var reconciliationStatuses: [String]

    /// 開團名稱
    var campaigns: [String]

    /// 幣別代碼
    var currencyCodes: [String]

    /// 可以選的訂單狀態
    var statuses: [OrderStatus]

    /// 還沒加入這張訂單的費用項目名稱
    var feeItems: [String]
}

// MARK: - Init

extension OrderEditOptions {

    /// 由共用模組的選項建立
    ///
    /// - Parameter options: 共用模組的選項
    init(_ options: SharedPresentation.orderedit.OrderEditOptions) {
        self.init(
            orderSources: options.orderSources,
            categories: options.categories,
            paymentMethods: options.paymentMethods,
            reconciliationStatuses: options.reconciliationStatuses,
            campaigns: options.campaigns,
            currencyCodes: options.currencyCodes,
            statuses: options.statuses.map { OrderStatus($0.status) },
            feeItems: options.feeItems
        )
    }
}

// MARK: - Computed Properties

#if DEBUG

extension OrderEditOptions {

    /// Preview 與測試使用的選項
    static var sample: Self {
        Self(
            orderSources: ["官網", "蝦皮"],
            categories: ["美妝", "服飾"],
            paymentMethods: ["信用卡", "銀行匯款"],
            reconciliationStatuses: ["未對帳", "已對帳"],
            campaigns: ["四月韓國團"],
            currencyCodes: ["JPY", "KRW", "TWD"],
            statuses: [.quoting, .confirmed, .purchased],
            feeItems: ["包材費"]
        )
    }
}

#endif
