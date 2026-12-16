//
//  LedgerOrderFeeBaseAmountsTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/11/18.
//

import Foundation
import Testing

@testable import BuyLedger

/// `LedgerOrder.feeBaseAmounts` 的單元測試，涵蓋兩種費用基準金額的取值
struct LedgerOrderFeeBaseAmountsTests {

    /// 驗證國外刷卡支付金額為商品成本加來源國當地運費，收款金額取實際收款，其他運費不計入
    @Test
    func feeBaseAmounts_有商品成本與來源國運費_國外刷卡支付為成本加運費且收款取收款金額() {
        // Given
        let order = LedgerOrder.fixture(
            itemCost: 1000,
            domesticShipping: 50,
            internationalShipping: 80,
            foreignDomesticShipping: 200,
            chargedAmount: 1770
        )

        // When
        let bases = order.feeBaseAmounts

        // Then
        #expect(bases == FeeBaseAmounts(foreignCardPayment: 1200, chargedAmount: 1770))
    }

    /// 驗證無卡補款與折抵金額不影響收款金額基準
    @Test
    func feeBaseAmounts_有無卡補款與折抵_收款金額不受影響() {
        // Given
        let order = LedgerOrder.fixture(
            itemCost: 1000,
            chargedAmount: 1770,
            cardlessDeductionAmount: 100,
            cardlessSupplementAmount: 300
        )

        // When
        let bases = order.feeBaseAmounts

        // Then
        #expect(bases == FeeBaseAmounts(foreignCardPayment: 1000, chargedAmount: 1770))
    }
}
