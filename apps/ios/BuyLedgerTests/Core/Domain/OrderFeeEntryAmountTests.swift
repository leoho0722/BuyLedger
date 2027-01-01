//
//  OrderFeeEntryAmountTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/11/18.
//

import Foundation
import Testing

@testable import BuyLedger

/// `OrderFeeEntry.amount(on:)` 的單元測試，涵蓋兩種算法、兩種基準與四種尾數處理
struct OrderFeeEntryAmountTests {

    // MARK: - Properties

    /// 六列範例，基準取國外刷卡支付金額 1033 與收款金額 1770
    private static let exampleCases: [ExampleCase] = [
        ExampleCase(
            name: "刷卡手續費",
            calculation: .rate,
            rateBase: .foreignCardPayment,
            value: "0.015",
            rounding: .unrounded,
            expected: "15.495"
        ),
        ExampleCase(
            name: "平台手續費",
            calculation: .rate,
            rateBase: .chargedAmount,
            value: "0.05",
            rounding: .roundUp,
            expected: "89"
        ),
        ExampleCase(
            name: "金流手續費",
            calculation: .rate,
            rateBase: .chargedAmount,
            value: "0.02",
            rounding: .unrounded,
            expected: "35.4"
        ),
        ExampleCase(
            name: "金流手續費",
            calculation: .rate,
            rateBase: .chargedAmount,
            value: "0.02",
            rounding: .roundHalfUp,
            expected: "35"
        ),
        ExampleCase(
            name: "金流手續費",
            calculation: .rate,
            rateBase: .chargedAmount,
            value: "0.02",
            rounding: .roundDown,
            expected: "35"
        ),
        ExampleCase(
            name: "包材費",
            calculation: .fixedAmount,
            rateBase: .chargedAmount, // 固定金額不使用基準
            value: "30",
            rounding: .unrounded,
            expected: "30"
        ),
    ]

    /// 兩種算法、兩種基準與四種尾數處理的十六列；比例數值 0.014，固定金額數值 30.5，基準取國外刷卡支付金額 1033 與收款金額 1770
    private static let combinationCases: [CombinationCase] = [
        CombinationCase(
            calculation: .rate,
            rateBase: .foreignCardPayment,
            value: "0.014",
            rounding: .unrounded,
            expected: "14.462"
        ),
        CombinationCase(
            calculation: .rate,
            rateBase: .foreignCardPayment,
            value: "0.014",
            rounding: .roundUp,
            expected: "15"
        ),
        CombinationCase(
            calculation: .rate,
            rateBase: .foreignCardPayment,
            value: "0.014",
            rounding: .roundHalfUp,
            expected: "14"
        ),
        CombinationCase(
            calculation: .rate,
            rateBase: .foreignCardPayment,
            value: "0.014",
            rounding: .roundDown,
            expected: "14"
        ),
        CombinationCase(
            calculation: .rate,
            rateBase: .chargedAmount,
            value: "0.014",
            rounding: .unrounded,
            expected: "24.78"
        ),
        CombinationCase(
            calculation: .rate,
            rateBase: .chargedAmount,
            value: "0.014",
            rounding: .roundUp,
            expected: "25"
        ),
        CombinationCase(
            calculation: .rate,
            rateBase: .chargedAmount,
            value: "0.014",
            rounding: .roundHalfUp,
            expected: "25"
        ),
        CombinationCase(
            calculation: .rate,
            rateBase: .chargedAmount,
            value: "0.014",
            rounding: .roundDown,
            expected: "24"
        ),
        // 固定金額不使用基準，以下兩種基準的結果應相同
        CombinationCase(
            calculation: .fixedAmount,
            rateBase: .foreignCardPayment,
            value: "30.5",
            rounding: .unrounded,
            expected: "30.5"
        ),
        CombinationCase(
            calculation: .fixedAmount,
            rateBase: .foreignCardPayment,
            value: "30.5",
            rounding: .roundUp,
            expected: "31"
        ),
        CombinationCase(
            calculation: .fixedAmount,
            rateBase: .foreignCardPayment,
            value: "30.5",
            rounding: .roundHalfUp,
            expected: "31"
        ),
        CombinationCase(
            calculation: .fixedAmount,
            rateBase: .foreignCardPayment,
            value: "30.5",
            rounding: .roundDown,
            expected: "30"
        ),
        CombinationCase(
            calculation: .fixedAmount,
            rateBase: .chargedAmount,
            value: "30.5",
            rounding: .unrounded,
            expected: "30.5"
        ),
        CombinationCase(
            calculation: .fixedAmount,
            rateBase: .chargedAmount,
            value: "30.5",
            rounding: .roundUp,
            expected: "31"
        ),
        CombinationCase(
            calculation: .fixedAmount,
            rateBase: .chargedAmount,
            value: "30.5",
            rounding: .roundHalfUp,
            expected: "31"
        ),
        CombinationCase(
            calculation: .fixedAmount,
            rateBase: .chargedAmount,
            value: "30.5",
            rounding: .roundDown,
            expected: "30"
        ),
    ]

    // spectra-scenario: order-fee-items / Amounts across calculations, bases and rounding modes
    // spectra-scenario: order-fee-items / Amounts across calculations, bases and rounding modes / fee entry amounts
    /// 驗證逐列以範例的算法、基準、數值與尾數處理建立費用後，算出的金額與表格相同
    ///
    /// - Parameter testCase: 範例中的一列
    @Test(arguments: OrderFeeEntryAmountTests.exampleCases)
    func amount_範例各列_金額與表格相同(testCase: ExampleCase) {
        // Given
        let bases = FeeBaseAmounts(
            foreignCardPayment: Decimal(literal: "1033"),
            chargedAmount: Decimal(literal: "1770")
        )
        let entry = OrderFeeEntry(
            name: testCase.name,
            calculation: testCase.calculation,
            rateBase: testCase.rateBase,
            rounding: testCase.rounding,
            value: Decimal(literal: testCase.value),
            origin: .other
        )

        // When
        let amount = entry.amount(on: bases)

        // Then
        #expect(amount == Decimal(literal: testCase.expected))
    }

    /// 驗證兩種算法乘兩種基準乘四種尾數處理的每個組合，算出的金額符合預期，固定金額的兩種基準結果相同
    ///
    /// - Parameter testCase: 組合中的一列
    @Test(arguments: OrderFeeEntryAmountTests.combinationCases)
    func amount_兩種算法乘兩種基準乘四種尾數處理_金額符合預期(testCase: CombinationCase) {
        // Given
        let bases = FeeBaseAmounts(
            foreignCardPayment: Decimal(literal: "1033"),
            chargedAmount: Decimal(literal: "1770")
        )
        let entry = makeEntry(
            calculation: testCase.calculation,
            rateBase: testCase.rateBase,
            value: testCase.value,
            rounding: testCase.rounding
        )

        // When
        let amount = entry.amount(on: bases)

        // Then
        #expect(amount == Decimal(literal: testCase.expected))
    }

    /// 驗證收款金額乘上比例 0.05 得 88.5 時，四捨五入與無條件捨去的結果不同
    @Test
    func amount_比例乘積恰為半數_四捨五入與捨去結果不同() {
        // Given
        let bases = FeeBaseAmounts(
            foreignCardPayment: Decimal(literal: "1033"),
            chargedAmount: Decimal(literal: "1770")
        )
        let roundHalfUpEntry = makeEntry(
            calculation: .rate,
            rateBase: .chargedAmount,
            value: "0.05",
            rounding: .roundHalfUp
        )
        let roundDownEntry = makeEntry(
            calculation: .rate,
            rateBase: .chargedAmount,
            value: "0.05",
            rounding: .roundDown
        )

        // When
        let roundHalfUpAmount = roundHalfUpEntry.amount(on: bases)
        let roundDownAmount = roundDownEntry.amount(on: bases)

        // Then
        #expect(roundHalfUpAmount == Decimal(literal: "89"))
        #expect(roundDownAmount == Decimal(literal: "88"))
    }

    // spectra-scenario: order-fee-items / A base amount that does not terminate
    /// 驗證基準金額除不盡、費用的精確值剛好是 1 元時，三種取整方式都得到 1 元，不因截斷而少 1 元
    ///
    /// - Parameter rounding: 會取整的尾數處理方式
    @Test(arguments: [FeeRounding.roundUp, .roundHalfUp, .roundDown])
    func amount_基準金額除不盡而費用剛好是整數_取整不少一元(rounding: FeeRounding) {
        // Given
        let bases = FeeBaseAmounts(foreignCardPayment: Decimal(200) / 3, chargedAmount: 0)
        let entry = makeEntry(
            calculation: .rate,
            rateBase: .foreignCardPayment,
            value: "0.015",
            rounding: rounding
        )

        // When
        let amount = entry.amount(on: bases)

        // Then
        #expect(amount == 1)
    }

    /// 驗證取整前只捨入到小數十位，第十位仍有數字的金額照樣進位
    @Test
    func amount_小數第十位有數字_無條件進位仍進一元() {
        // Given
        let bases = FeeBaseAmounts(foreignCardPayment: 0, chargedAmount: 0)
        let entry = makeEntry(
            calculation: .fixedAmount,
            rateBase: .chargedAmount,
            value: "1.0000000001",
            rounding: .roundUp
        )

        // When
        let amount = entry.amount(on: bases)

        // Then
        #expect(amount == 2)
    }

    /// 驗證比例乘積已是整數時，各種尾數處理的結果都不改變金額
    @Test
    func amount_比例乘積已是整數_四種尾數處理結果相同() {
        // Given
        let bases = FeeBaseAmounts(
            foreignCardPayment: Decimal(literal: "1033"),
            chargedAmount: Decimal(literal: "1000")
        )
        let entries = FeeRounding.allCases.map {
            makeEntry(
                calculation: .rate,
                rateBase: .chargedAmount,
                value: "0.05",
                rounding: $0
            )
        }

        // When
        let amounts = entries.map { $0.amount(on: bases) }

        // Then
        #expect(
            amounts == [
                Decimal(literal: "50"),
                Decimal(literal: "50"),
                Decimal(literal: "50"),
                Decimal(literal: "50"),
            ]
        )
    }
}

// MARK: - Nested Types

extension OrderFeeEntryAmountTests {

    /// 範例中的一列，數值與預期金額以字串記載
    struct ExampleCase: Sendable {

        /// 費用名稱
        let name: String

        /// 計算方式
        let calculation: FeeCalculation

        /// 比例基準；固定金額時不使用
        let rateBase: FeeRateBase

        /// 數值字串
        let value: String

        /// 尾數處理方式
        let rounding: FeeRounding

        /// 預期金額字串
        let expected: String
    }

    /// 組合測試的一列，數值與預期金額以字串記載
    struct CombinationCase: Sendable {

        /// 計算方式
        let calculation: FeeCalculation

        /// 比例基準；固定金額時不使用
        let rateBase: FeeRateBase

        /// 數值字串
        let value: String

        /// 尾數處理方式
        let rounding: FeeRounding

        /// 預期金額字串
        let expected: String
    }
}

// MARK: - Private Method

private extension OrderFeeEntryAmountTests {

    /// 建立只用於金額計算的費用快照，名稱與來源不影響金額
    ///
    /// - Parameters:
    ///   - calculation: 計算方式
    ///   - rateBase: 比例基準
    ///   - value: 數值字串
    ///   - rounding: 尾數處理方式
    /// - Returns: 費用快照
    func makeEntry(
        calculation: FeeCalculation,
        rateBase: FeeRateBase,
        value: String,
        rounding: FeeRounding
    ) -> OrderFeeEntry {
        OrderFeeEntry(
            name: "測試費用",
            calculation: calculation,
            rateBase: rateBase,
            rounding: rounding,
            value: Decimal(literal: value),
            origin: .other
        )
    }
}
