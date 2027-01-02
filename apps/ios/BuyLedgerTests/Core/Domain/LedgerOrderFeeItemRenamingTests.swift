//
//  LedgerOrderFeeItemRenamingTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/11/19.
//

import Foundation
import Testing

@testable import BuyLedger

/// `LedgerOrder.renamingFeeItem(from:to:)` 的單元測試，涵蓋改名後的合併位置與來源、沒有同名費用，以及找不到舊名稱的情況
struct LedgerOrderFeeItemRenamingTests {

    // spectra-scenario: order-fee-items / A rename that is not a merge still combines same-name entries
    /// 驗證改名造成同一張訂單出現兩筆同名費用時，合併為不處理尾數的固定金額，名稱、基準與來源沿用原本的那筆
    @Test
    func renamingFeeItem_非合併的改名與既有同名費用重複_合併為未處理尾數的固定金額() {
        // Given
        let order = LedgerOrder.fixture(
            feeEntries: [
                OrderFeeEntry(
                    name: "包材費",
                    calculation: .fixedAmount,
                    rateBase: .chargedAmount,
                    rounding: .unrounded,
                    value: Decimal(literal: "30"),
                    origin: .other
                ),
                // 固定金額不比較基準，兩筆的基準刻意給不同值
                OrderFeeEntry(
                    name: "運費補貼",
                    calculation: .fixedAmount,
                    rateBase: .foreignCardPayment,
                    rounding: .unrounded,
                    value: Decimal(literal: "20"),
                    origin: .orderSource
                ),
            ]
        )

        // When
        let result = order.renamingFeeItem(from: "運費補貼", to: "包材費")

        // Then
        #expect(
            result.feeEntries == [
                OrderFeeEntry(
                    name: "包材費",
                    calculation: .fixedAmount,
                    rateBase: .chargedAmount,
                    rounding: .unrounded,
                    value: Decimal(literal: "50"),
                    origin: .other
                ),
            ]
        )
    }

    /// 驗證兩筆比例費用的基準不同時，以訂單自己的國外刷卡支付金額與收款金額各算出金額再相加
    @Test
    func renamingFeeItem_同名的比例費用基準不同_以訂單的基準金額合成固定金額() {
        // Given
        let order = LedgerOrder.fixture(
            itemCost: 1000,
            foreignDomesticShipping: 33,
            chargedAmount: 1770,
            feeEntries: [
                OrderFeeEntry(
                    name: "金流手續費",
                    calculation: .rate,
                    rateBase: .chargedAmount,
                    rounding: .unrounded,
                    value: Decimal(literal: "0.02"),
                    origin: .paymentMethod
                ),
                OrderFeeEntry(
                    name: "金流費",
                    calculation: .rate,
                    rateBase: .foreignCardPayment,
                    rounding: .unrounded,
                    value: Decimal(literal: "0.01"),
                    origin: .other
                ),
            ]
        )

        // When
        let result = order.renamingFeeItem(from: "金流費", to: "金流手續費")

        // Then
        #expect(
            result.feeEntries == [
                OrderFeeEntry(
                    name: "金流手續費",
                    calculation: .fixedAmount,
                    rateBase: .chargedAmount,
                    rounding: .unrounded,
                    value: Decimal(literal: "45.73"),
                    origin: .paymentMethod
                ),
            ]
        )
    }

    /// 驗證既有同名費用排在被改名的費用之後時，合併結果留在既有費用的位置，來源沿用既有費用
    @Test
    func renamingFeeItem_既有同名費用排在後面_合併結果留在既有費用的位置與來源() {
        // Given
        let entries = [
            OrderFeeEntry(
                name: "運費補貼",
                calculation: .fixedAmount,
                rateBase: .chargedAmount,
                rounding: .unrounded,
                value: Decimal(literal: "20"),
                origin: .orderSource
            ),
            OrderFeeEntry(
                name: "運費",
                calculation: .fixedAmount,
                rateBase: .chargedAmount,
                rounding: .unrounded,
                value: Decimal(literal: "15"),
                origin: .other
            ),
            OrderFeeEntry(
                name: "包材費",
                calculation: .fixedAmount,
                rateBase: .chargedAmount,
                rounding: .unrounded,
                value: Decimal(literal: "30"),
                origin: .other
            ),
        ]
        let order = LedgerOrder.fixture(feeEntries: entries)

        // When
        let result = order.renamingFeeItem(from: "運費補貼", to: "包材費")

        // Then
        #expect(
            result.feeEntries == [
                entries[1],
                OrderFeeEntry(
                    name: "包材費",
                    calculation: .fixedAmount,
                    rateBase: .chargedAmount,
                    rounding: .unrounded,
                    value: Decimal(literal: "50"),
                    origin: .other
                ),
            ]
        )
    }

    /// 驗證改名的目標名稱沒有同名費用時，只替換名稱，其餘欄位、位置與來源都不變
    @Test
    func renamingFeeItem_沒有同名費用_只改名並保留位置與來源() {
        // Given
        let entries = [
            OrderFeeEntry(
                name: "包材費",
                calculation: .fixedAmount,
                rateBase: .chargedAmount,
                rounding: .unrounded,
                value: Decimal(literal: "30"),
                origin: .other
            ),
            OrderFeeEntry(
                name: "運費補貼",
                calculation: .fixedAmount,
                rateBase: .chargedAmount,
                rounding: .unrounded,
                value: Decimal(literal: "20"),
                origin: .orderSource
            ),
            OrderFeeEntry(
                name: "運費",
                calculation: .fixedAmount,
                rateBase: .chargedAmount,
                rounding: .unrounded,
                value: Decimal(literal: "15"),
                origin: .other
            ),
        ]
        let order = LedgerOrder.fixture(feeEntries: entries)

        // When
        let result = order.renamingFeeItem(from: "運費補貼", to: "郵資")

        // Then
        #expect(
            result.feeEntries == [
                entries[0],
                OrderFeeEntry(
                    name: "郵資",
                    calculation: .fixedAmount,
                    rateBase: .chargedAmount,
                    rounding: .unrounded,
                    value: Decimal(literal: "20"),
                    origin: .orderSource
                ),
                entries[2],
            ]
        )
    }

    /// 驗證費用清單中沒有要改名的費用時，原樣回傳訂單
    @Test
    func renamingFeeItem_找不到舊名稱_原樣回傳訂單() {
        // Given
        let order = LedgerOrder.fixture(
            feeEntries: [
                OrderFeeEntry(
                    name: "包材費",
                    calculation: .fixedAmount,
                    rateBase: .chargedAmount,
                    rounding: .unrounded,
                    value: Decimal(literal: "30"),
                    origin: .other
                ),
                OrderFeeEntry(
                    name: "運費",
                    calculation: .fixedAmount,
                    rateBase: .chargedAmount,
                    rounding: .unrounded,
                    value: Decimal(literal: "15"),
                    origin: .other
                ),
            ]
        )

        // When
        let result = order.renamingFeeItem(from: "不存在的費用", to: "郵資")

        // Then
        #expect(result == order)
    }
}
