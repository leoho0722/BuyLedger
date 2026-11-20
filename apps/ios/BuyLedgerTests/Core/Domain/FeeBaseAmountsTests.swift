//
//  FeeBaseAmountsTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/11/18.
//

import Foundation
import Testing

@testable import BuyLedger

/// `FeeBaseAmounts` 的單元測試，涵蓋由訂單成本建立時國外刷卡支付金額的計算
struct FeeBaseAmountsTests {

    // spectra-scenario: order-fee-items / Amounts across calculations, bases and rounding modes
    /// 驗證以商品成本與來源國運費建立時，國外刷卡支付金額為兩者相加，收款金額照傳入的值
    @Test
    func init_商品成本加來源國運費_國外刷卡支付金額為兩者相加() {
        // Given
        let itemCost = Decimal.literal("1000")
        let foreignDomesticShipping = Decimal.literal("33")
        let chargedAmount = Decimal.literal("1770")

        // When
        let bases = FeeBaseAmounts(
            itemCost: itemCost,
            foreignDomesticShipping: foreignDomesticShipping,
            chargedAmount: chargedAmount
        )

        // Then
        #expect(bases.foreignCardPayment == Decimal.literal("1033"))
        #expect(bases.chargedAmount == Decimal.literal("1770"))
    }
}
