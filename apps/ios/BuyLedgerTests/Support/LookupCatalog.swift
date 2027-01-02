//
//  LookupCatalog.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/8/1.
//

@testable import BuyLedger

/// 測試從共用資料庫讀回的五種主檔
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
