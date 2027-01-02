//
//  OrderSourceInfo.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/11/18.
//

@testable import BuyLedger

/// 測試放進與讀回共用資料庫的訂單來源
struct OrderSourceInfo: Equatable, Sendable {

    // MARK: - Properties

    /// 訂單來源名稱
    let name: String

    /// 此來源套用的費用數值
    let fees: [FeeItemValue]

    /// 此來源可接受的付款方式與各自的費用數值
    let acceptedPaymentMethods: [AcceptedPaymentMethod]
}
