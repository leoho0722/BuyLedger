//
//  FeeBaseAmountsTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/11/18.
//

import Foundation
import Testing

@testable import BuyLedger

/// `FeeBaseAmounts` 的單元測試，涵蓋由訂單成本建立時國外刷卡支付金額的計算，以及依比例基準取出基準金額
struct FeeBaseAmountsTests {

    // MARK: - Properties

    /// 依比例基準取金額的兩列：國外刷卡支付金額取 1,033，收款金額取 1,770
    private static let amountCases: [AmountCase] = [
        AmountCase(rateBase: .foreignCardPayment, expectedAmount: "1033"),
        AmountCase(rateBase: .chargedAmount, expectedAmount: "1770"),
    ]

    // spectra-scenario: order-fee-items / Amounts across calculations, bases and rounding modes
    /// 驗證以商品成本與來源國運費建立時，國外刷卡支付金額為兩者相加，收款金額照傳入的值
    @Test
    func init_商品成本加來源國運費_國外刷卡支付金額為兩者相加() {
        // Given
        let itemCost = Decimal(literal: "1000")
        let foreignDomesticShipping = Decimal(literal: "33")
        let chargedAmount = Decimal(literal: "1770")

        // When
        let bases = FeeBaseAmounts(
            itemCost: itemCost,
            foreignDomesticShipping: foreignDomesticShipping,
            chargedAmount: chargedAmount
        )

        // Then
        #expect(bases.foreignCardPayment == Decimal(literal: "1033"))
        #expect(bases.chargedAmount == Decimal(literal: "1770"))
    }

    // spectra-scenario: order-fee-items / Amounts across calculations, bases and rounding modes
    /// 驗證依比例基準取金額時，國外刷卡支付金額基準取 1,033，收款金額基準取 1,770，兩種基準不會互相取代
    ///
    /// - Parameter testCase: 比例基準與預期取出的基準金額
    @Test(arguments: FeeBaseAmountsTests.amountCases)
    func amount_依比例基準_回傳對應的基準金額(testCase: AmountCase) {
        // Given
        let bases = FeeBaseAmounts(
            foreignCardPayment: Decimal(literal: "1033"),
            chargedAmount: Decimal(literal: "1770")
        )

        // When
        let amount = bases.amount(for: testCase.rateBase)

        // Then
        #expect(amount == Decimal(literal: testCase.expectedAmount))
    }
}

// MARK: - Nested Types

extension FeeBaseAmountsTests {

    /// 依比例基準取金額的一列，預期金額以字串記載
    struct AmountCase: Sendable {

        /// 要取金額的比例基準
        let rateBase: FeeRateBase

        /// 預期取出的基準金額字串
        let expectedAmount: String
    }
}
