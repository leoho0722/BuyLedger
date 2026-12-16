//
//  OrderFeeEntryCreationTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/15.
//

import Foundation
import Testing

@testable import BuyLedger

/// `OrderFeeEntry` 由費用項目建立的單元測試，涵蓋設定取自費用項目、數值與來源取自參數
struct OrderFeeEntryCreationTests {

    /// 驗證比例費用項目建立費用時，名稱、算法、基準與尾數處理取自費用項目，數值與來源取自參數而非預設值
    @Test
    func init_比例費用項目_設定取自費用項目且數值與來源取自參數() {
        // Given
        let feeItem = FeeItemInfo.fixture(
            name: "平台手續費",
            calculation: .rate,
            rateBase: .foreignCardPayment,
            rounding: .roundUp,
            defaultValue: Decimal.literal("0.05"),
            appliesToNewOrders: true
        )

        // When
        let entry = OrderFeeEntry(
            feeItem: feeItem,
            value: Decimal.literal("0.03"),
            origin: .orderSource
        )

        // Then
        #expect(entry.name == "平台手續費")
        #expect(entry.calculation == .rate)
        #expect(entry.rateBase == .foreignCardPayment)
        #expect(entry.rounding == .roundUp)
        #expect(entry.value == Decimal.literal("0.03"))
        #expect(entry.origin == .orderSource)
    }

    /// 驗證固定金額費用項目建立費用時，算法與尾數處理取自費用項目，數值與來源取自參數而非預設值
    @Test
    func init_固定金額費用項目_設定取自費用項目且數值與來源取自參數() {
        // Given
        let feeItem = FeeItemInfo.fixture(
            name: "包材費",
            calculation: .fixedAmount,
            rateBase: .chargedAmount,
            rounding: .roundDown,
            defaultValue: Decimal.literal("30"),
            appliesToNewOrders: false
        )

        // When
        let entry = OrderFeeEntry(
            feeItem: feeItem,
            value: Decimal.literal("45"),
            origin: .paymentMethod
        )

        // Then
        #expect(entry.name == "包材費")
        #expect(entry.calculation == .fixedAmount)
        #expect(entry.rateBase == .chargedAmount)
        #expect(entry.rounding == .roundDown)
        #expect(entry.value == Decimal.literal("45"))
        #expect(entry.origin == .paymentMethod)
    }
}
