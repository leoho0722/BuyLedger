//
//  OrderSourceInfo+Fixture.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/11/18.
//

import Foundation

@testable import BuyLedger

// MARK: - Internal Method

extension OrderSourceInfo {

    /// 建立測試用訂單來源，未指定的費用與接受的付款方式預設為空
    ///
    /// - Parameters:
    ///   - name: 訂單來源名稱
    ///   - fees: 此來源套用的費用數值
    ///   - acceptedPaymentMethods: 此來源可接受的付款方式與各自的費用數值
    /// - Returns: 套用參數後的訂單來源
    static func fixture(
        name: String = "fixture-order-source",
        fees: [FeeItemValue] = [],
        acceptedPaymentMethods: [AcceptedPaymentMethod] = []
    ) -> OrderSourceInfo {
        OrderSourceInfo(name: name, fees: fees, acceptedPaymentMethods: acceptedPaymentMethods)
    }
}
