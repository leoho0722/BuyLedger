//
//  OrderFeeEntryCombinationTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/11/18.
//

import Foundation
import Testing

@testable import BuyLedger

/// `OrderFeeEntry` 同名費用合併的單元測試，涵蓋合併數值、算法、基準與尾數處理不同時合成固定金額
struct OrderFeeEntryCombinationTests {

    // MARK: - Properties

    /// 範例三列，收款金額 1770；每列的保留費用、被合併費用與預期的合成費用
    private static let mergeCases: [MergeCase] = [
        MergeCase(
            kept: OrderFeeEntry(
                name: "金流手續費",
                calculation: .rate,
                rateBase: .chargedAmount,
                rounding: .unrounded,
                value: Decimal(literal: "0.02"),
                origin: .paymentMethod
            ),
            merged: OrderFeeEntry(
                name: "金流費",
                calculation: .rate,
                rateBase: .chargedAmount,
                rounding: .unrounded,
                value: Decimal(literal: "0.005"),
                origin: .other
            ),
            expected: OrderFeeEntry(
                name: "金流手續費",
                calculation: .rate,
                rateBase: .chargedAmount,
                rounding: .unrounded,
                value: Decimal(literal: "0.025"),
                origin: .paymentMethod
            )
        ),
        MergeCase(
            kept: OrderFeeEntry(
                name: "金流手續費",
                calculation: .rate,
                rateBase: .chargedAmount,
                rounding: .unrounded,
                value: Decimal(literal: "0.02"),
                origin: .paymentMethod
            ),
            merged: OrderFeeEntry(
                name: "金流費",
                calculation: .fixedAmount,
                rateBase: .chargedAmount,
                rounding: .unrounded,
                value: Decimal(literal: "10"),
                origin: .other
            ),
            expected: OrderFeeEntry(
                name: "金流手續費",
                calculation: .fixedAmount,
                rateBase: .chargedAmount,
                rounding: .unrounded,
                value: Decimal(literal: "45.4"),
                origin: .paymentMethod
            )
        ),
        MergeCase(
            kept: OrderFeeEntry(
                name: "金流手續費",
                calculation: .rate,
                rateBase: .chargedAmount,
                rounding: .roundDown,
                value: Decimal(literal: "0.02"),
                origin: .paymentMethod
            ),
            merged: OrderFeeEntry(
                name: "金流費",
                calculation: .rate,
                rateBase: .chargedAmount,
                rounding: .roundDown,
                value: Decimal(literal: "0.005"),
                origin: .other
            ),
            expected: OrderFeeEntry(
                name: "金流手續費",
                calculation: .fixedAmount,
                rateBase: .chargedAmount,
                rounding: .unrounded,
                value: Decimal(literal: "43"),
                origin: .paymentMethod
            )
        ),
    ]

    /// 只有一邊處理尾數的兩列，兩筆費用都是比例、收款基準，合成後為不處理尾數的固定金額；收款金額 1770
    private static let oneSidedRoundingCases: [MergeCase] = [
        MergeCase(
            kept: OrderFeeEntry(
                name: "金流手續費",
                calculation: .rate,
                rateBase: .chargedAmount,
                rounding: .unrounded,
                value: Decimal(literal: "0.02"),
                origin: .paymentMethod
            ),
            merged: OrderFeeEntry(
                name: "金流費",
                calculation: .rate,
                rateBase: .chargedAmount,
                rounding: .roundDown,
                value: Decimal(literal: "0.005"),
                origin: .other
            ),
            expected: OrderFeeEntry(
                name: "金流手續費",
                calculation: .fixedAmount,
                rateBase: .chargedAmount,
                rounding: .unrounded,
                value: Decimal(literal: "43.4"),
                origin: .paymentMethod
            )
        ),
        MergeCase(
            kept: OrderFeeEntry(
                name: "金流手續費",
                calculation: .rate,
                rateBase: .chargedAmount,
                rounding: .roundDown,
                value: Decimal(literal: "0.02"),
                origin: .paymentMethod
            ),
            merged: OrderFeeEntry(
                name: "金流費",
                calculation: .rate,
                rateBase: .chargedAmount,
                rounding: .unrounded,
                value: Decimal(literal: "0.005"),
                origin: .other
            ),
            expected: OrderFeeEntry(
                name: "金流手續費",
                calculation: .fixedAmount,
                rateBase: .chargedAmount,
                rounding: .unrounded,
                value: Decimal(literal: "43.85"),
                origin: .paymentMethod
            )
        ),
    ]

    /// 國外刷卡支付金額 1033 與收款金額 1770；範例的比例費用以收款金額為基準，國外刷卡支付金額不使用
    private let bases = FeeBaseAmounts(
        foreignCardPayment: Decimal(literal: "1033"),
        chargedAmount: Decimal(literal: "1770")
    )

    /// 驗證固定金額合成時，數值為兩個金額相加，名稱、基準與來源沿用保留的費用，尾數處理為不處理
    @Test
    func combinedAsFixedAmount_兩個金額相加_沿用保留費用的名稱基準與來源() {
        // Given
        let kept = OrderFeeEntry(
            name: "金流手續費",
            calculation: .rate,
            rateBase: .chargedAmount,
            rounding: .roundDown,
            value: Decimal(literal: "0.02"),
            origin: .paymentMethod
        )

        // When
        let result = kept.combinedAsFixedAmount(
            keptAmount: Decimal(literal: "35.4"),
            mergedAmount: Decimal(literal: "10")
        )

        // Then
        #expect(
            result == OrderFeeEntry(
                name: "金流手續費",
                calculation: .fixedAmount,
                rateBase: .chargedAmount,
                rounding: .unrounded,
                value: Decimal(literal: "45.4"),
                origin: .paymentMethod
            )
        )
    }

    // spectra-scenario: lookup-management / Merging fee items combines same-name entries on an order / combined entries for an order with charged amount 1770
    /// 驗證逐列兩筆同名費用合併後，數值、算法與尾數處理符合範例
    ///
    /// - Parameter testCase: 範例中的一列
    @Test(arguments: OrderFeeEntryCombinationTests.mergeCases)
    func combined_兩筆同名費用依範例合併_合成結果符合預期(testCase: MergeCase) {
        // Given
        let kept = testCase.kept
        let merged = testCase.merged

        // When
        let result = kept.combined(with: merged, on: bases)

        // Then
        #expect(result == testCase.expected)
    }

    /// 驗證兩筆比例費用的基準不同時，不直接相加數值，合成為各自金額相加的固定金額
    @Test
    func combined_兩筆比例費用基準不同_合成為各自金額相加的固定金額() {
        // Given
        let kept = OrderFeeEntry(
            name: "金流手續費",
            calculation: .rate,
            rateBase: .chargedAmount,
            rounding: .unrounded,
            value: Decimal(literal: "0.02"),
            origin: .paymentMethod
        )
        let merged = OrderFeeEntry(
            name: "金流費",
            calculation: .rate,
            rateBase: .foreignCardPayment,
            rounding: .unrounded,
            value: Decimal(literal: "0.01"),
            origin: .other
        )

        // When
        let result = kept.combined(with: merged, on: bases)

        // Then
        #expect(
            result == OrderFeeEntry(
                name: "金流手續費",
                calculation: .fixedAmount,
                rateBase: .chargedAmount,
                rounding: .unrounded,
                value: Decimal(literal: "45.73"),
                origin: .paymentMethod
            )
        )
    }

    /// 驗證兩筆比例費用只有一邊處理尾數時，不直接相加數值，合成為各自套用尾數處理後金額相加的固定金額
    ///
    /// - Parameter testCase: 一邊處理尾數、一邊不處理尾數的一列
    @Test(arguments: OrderFeeEntryCombinationTests.oneSidedRoundingCases)
    func combined_只有一邊處理尾數_合成為固定金額(testCase: MergeCase) {
        // Given
        let kept = testCase.kept
        let merged = testCase.merged

        // When
        let result = kept.combined(with: merged, on: bases)

        // Then
        #expect(result == testCase.expected)
    }
}

// MARK: - Nested Types

extension OrderFeeEntryCombinationTests {

    /// 範例中的一列，包含保留費用、被合併費用與預期的合成費用
    struct MergeCase: Sendable {

        /// 保留的費用
        let kept: OrderFeeEntry

        /// 被合併的費用
        let merged: OrderFeeEntry

        /// 預期的合成費用
        let expected: OrderFeeEntry
    }
}
