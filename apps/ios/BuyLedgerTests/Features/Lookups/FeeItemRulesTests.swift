//
//  FeeItemRulesTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/11/18.
//

import Foundation
import Testing

@testable import BuyLedger

/// `FeeItemRules` 的單元測試，涵蓋費用項目值的合法範圍，以及修改計算方式時引用它的訂單來源
struct FeeItemRulesTests {

    // MARK: - Properties

    /// 值合法與不合法的費用項目，含比例與固定金額的邊界
    private static let violationExamples: [ViolationExample] = [
        ViolationExample(
            feeItem: FeeItemInfo.fixture(name: "刷卡手續費", calculation: .rate, defaultValue: 0),
            expectedViolation: nil
        ),
        ViolationExample(
            feeItem: FeeItemInfo.fixture(name: "刷卡手續費", calculation: .rate, defaultValue: 1),
            expectedViolation: nil
        ),
        ViolationExample(
            feeItem: FeeItemInfo.fixture(
                name: "刷卡手續費",
                calculation: .rate,
                defaultValue: Decimal.literal("0.015")
            ),
            expectedViolation: nil
        ),
        ViolationExample(
            feeItem: FeeItemInfo.fixture(name: "包材費", calculation: .fixedAmount, defaultValue: 0),
            expectedViolation: nil
        ),
        ViolationExample(
            feeItem: FeeItemInfo.fixture(name: "包材費", calculation: .fixedAmount, defaultValue: 30),
            expectedViolation: nil
        ),
        ViolationExample(
            feeItem: FeeItemInfo.fixture(name: "", calculation: .fixedAmount, defaultValue: 30),
            expectedViolation: .emptyName
        ),
        ViolationExample(
            feeItem: FeeItemInfo.fixture(name: " \n ", calculation: .rate, defaultValue: 0),
            expectedViolation: .emptyName
        ),
        ViolationExample(
            feeItem: FeeItemInfo.fixture(
                name: "刷卡手續費",
                calculation: .rate,
                defaultValue: Decimal.literal("1.2")
            ),
            expectedViolation: .rateOutOfRange
        ),
        ViolationExample(
            feeItem: FeeItemInfo.fixture(
                name: "刷卡手續費",
                calculation: .rate,
                defaultValue: Decimal.literal("-0.01")
            ),
            expectedViolation: .rateOutOfRange
        ),
        ViolationExample(
            feeItem: FeeItemInfo.fixture(name: "包材費", calculation: .fixedAmount, defaultValue: -1),
            expectedViolation: .negativeFixedAmount
        ),
    ]

    /// 修改前的平台手續費：比例、收款、無條件進位
    private let platformFee = FeeItemInfo.fixture(
        name: "平台手續費",
        calculation: .rate,
        rateBase: .chargedAmount,
        rounding: .roundUp,
        defaultValue: Decimal.literal("0.05")
    )

    /// 驗證名稱與數值同時不合法時，仍優先回報空白名稱
    ///
    /// - Parameter calculation: 同時違反名稱規則的計算方式
    @Test(arguments: [FeeCalculation.rate, .fixedAmount])
    func violation_名稱與數值都不合法_優先回傳空白名稱(calculation: FeeCalculation) {
        // Given
        let feeItem = FeeItemInfo.fixture(name: " \n ", calculation: calculation, defaultValue: -1)

        // When
        let violation = FeeItemRules.violation(of: feeItem)

        // Then
        #expect(violation == .emptyName)
    }

    /// 驗證費用項目的名稱與值依計算方式檢查：名稱不可空白，比例限 0 至 1，固定金額不得為負
    ///
    /// - Parameter example: 要檢查的費用項目與預期的違規原因，合法時為 `nil`
    @Test(arguments: FeeItemRulesTests.violationExamples)
    func violation_名稱與值依計算方式檢查_回傳第一個違規或nil(example: ViolationExample) {
        // Given
        let feeItem = example.feeItem

        // When
        let violation = FeeItemRules.violation(of: feeItem)

        // Then
        #expect(violation == example.expectedViolation)
    }

    /// 驗證名稱前後的空白與換行會去除，其餘欄位不變
    @Test
    func normalized_名稱含前後空白_只去除名稱前後的空白() {
        // Given
        let feeItem = FeeItemInfo.fixture(
            name: " \n包材費\t ",
            calculation: .fixedAmount,
            rounding: .roundUp,
            defaultValue: 30,
            appliesToNewOrders: true
        )

        // When
        let normalized = FeeItemRules.normalized(feeItem)

        // Then
        #expect(
            normalized == FeeItemInfo(
                name: "包材費",
                calculation: .fixedAmount,
                rateBase: .chargedAmount,
                rounding: .roundUp,
                defaultValue: 30,
                appliesToNewOrders: true
            )
        )
    }

    /// 驗證計算方式由比例改成固定金額時，列出以自身費用引用該費用項目的訂單來源
    @Test
    func orderSourcesBlockingCalculationChange_自身費用引用_列出引用的訂單來源() {
        // Given
        let original = platformFee
        let edited = FeeItemInfo.fixture(name: "平台手續費", calculation: .fixedAmount)
        let orderSources = [
            OrderSourceInfo.fixture(
                name: "蝦皮",
                fees: [FeeItemValue(feeItemName: "平台手續費", value: 1)]
            ),
            OrderSourceInfo.fixture(name: "IG"),
        ]

        // When
        let blocking = FeeItemRules.orderSourcesBlockingCalculationChange(
            from: original,
            to: edited,
            in: orderSources
        )

        // Then
        #expect(blocking == ["蝦皮"])
    }

    /// 驗證只有接受的付款方式組合引用該費用項目時，同樣列出訂單來源，並依名稱排序
    @Test
    func orderSourcesBlockingCalculationChange_組合引用且多個來源_依名稱排序() {
        // Given
        let original = platformFee
        let edited = FeeItemInfo.fixture(name: "平台手續費", calculation: .fixedAmount)
        let value = FeeItemValue(feeItemName: "平台手續費", value: 1)
        let orderSources = [
            OrderSourceInfo.fixture(name: "蝦皮", fees: [value]),
            OrderSourceInfo.fixture(
                name: "IG",
                acceptedPaymentMethods: [
                    AcceptedPaymentMethod(paymentMethodName: "信用卡", fees: [value]),
                ]
            ),
        ]

        // When
        let blocking = FeeItemRules.orderSourcesBlockingCalculationChange(
            from: original,
            to: edited,
            in: orderSources
        )

        // Then
        // zh-Hant 的排序規則把漢字排在拉丁字母前
        #expect(blocking == ["蝦皮", "IG"])
    }

    /// 驗證計算方式沒有改變時，即使被引用也回傳空陣列
    @Test
    func orderSourcesBlockingCalculationChange_算法未變_回傳空陣列() {
        // Given
        let original = platformFee
        let edited = FeeItemInfo.fixture(
            name: "平台手續費",
            calculation: .rate,
            rounding: .unrounded,
            defaultValue: Decimal.literal("0.06")
        )
        let orderSources = [
            OrderSourceInfo.fixture(
                name: "蝦皮",
                fees: [FeeItemValue(feeItemName: "平台手續費", value: 1)]
            ),
        ]

        // When
        let blocking = FeeItemRules.orderSourcesBlockingCalculationChange(
            from: original,
            to: edited,
            in: orderSources
        )

        // Then
        #expect(blocking == [])
    }

    /// 驗證計算方式改變但沒有任何訂單來源引用該費用項目時，回傳空陣列
    @Test
    func orderSourcesBlockingCalculationChange_沒有來源引用_回傳空陣列() {
        // Given
        let original = platformFee
        let edited = FeeItemInfo.fixture(name: "平台手續費", calculation: .fixedAmount)
        let orderSources = [
            OrderSourceInfo.fixture(
                name: "蝦皮",
                fees: [FeeItemValue(feeItemName: "金流手續費", value: 1)]
            ),
        ]

        // When
        let blocking = FeeItemRules.orderSourcesBlockingCalculationChange(
            from: original,
            to: edited,
            in: orderSources
        )

        // Then
        #expect(blocking == [])
    }

    /// 驗證被改名那筆被引用、送出的計算方式與已存的不同時 (第一步)，列出引用被改名那筆的訂單來源
    @Test
    func mergeBlockers_被改名那筆被引用且送出算法不同於已存_列出引用的訂單來源() {
        // Given
        let original = FeeItemInfo.fixture(name: "平台費", calculation: .rate)
        let edited = FeeItemInfo.fixture(name: "平台手續費", calculation: .fixedAmount)
        let existing = FeeItemInfo.fixture(name: "平台手續費", calculation: .fixedAmount)
        let orderSources = [
            OrderSourceInfo.fixture(name: "蝦皮", fees: [FeeItemValue(feeItemName: "平台費", value: 1)]),
        ]

        // When
        let blockers = FeeItemRules.mergeBlockers(
            renamed: original,
            edited: edited,
            existing: existing,
            in: orderSources
        )

        // Then
        #expect(blockers == ["蝦皮"])
    }

    /// 驗證被改名那筆沒被引用、既有名稱那筆被引用且送出的算法與它不同時 (第二步)，列出引用既有名稱的訂單來源
    @Test
    func mergeBlockers_既有名稱被引用且送出算法與它不同_列出引用的訂單來源() {
        // Given
        let original = FeeItemInfo.fixture(name: "平台費", calculation: .rate)
        let edited = FeeItemInfo.fixture(name: "平台手續費", calculation: .fixedAmount)
        let existing = FeeItemInfo.fixture(name: "平台手續費", calculation: .rate)
        let orderSources = [
            OrderSourceInfo.fixture(
                name: "IG",
                acceptedPaymentMethods: [
                    AcceptedPaymentMethod(
                        paymentMethodName: "信用卡",
                        fees: [FeeItemValue(feeItemName: "平台手續費", value: 1)]
                    ),
                ]
            ),
        ]

        // When
        let blockers = FeeItemRules.mergeBlockers(
            renamed: original,
            edited: edited,
            existing: existing,
            in: orderSources
        )

        // Then
        #expect(blockers == ["IG"])
    }

    /// 驗證被改名那筆被引用、送出的算法沒變但與既有名稱那筆不同時 (第二步)，列出引用被改名那筆的訂單來源
    @Test
    func mergeBlockers_被改名那筆被引用且兩邊算法不同_列出引用被改名那筆的訂單來源() {
        // Given
        let original = FeeItemInfo.fixture(name: "平台費", calculation: .fixedAmount)
        let edited = FeeItemInfo.fixture(name: "平台手續費", calculation: .fixedAmount)
        let existing = FeeItemInfo.fixture(name: "平台手續費", calculation: .rate)
        let orderSources = [
            OrderSourceInfo.fixture(
                name: "蝦皮",
                fees: [FeeItemValue(feeItemName: "平台費", value: 30)]
            ),
        ]

        // When
        let blockers = FeeItemRules.mergeBlockers(
            renamed: original,
            edited: edited,
            existing: existing,
            in: orderSources
        )

        // Then
        #expect(blockers == ["蝦皮"])
    }

    /// 驗證兩邊都被引用且算法不同時，列出兩邊引用的全部訂單來源，不重複並依名稱排序
    @Test
    func mergeBlockers_兩邊都被引用且算法不同_列出全部引用者且不重複() {
        // Given
        let original = FeeItemInfo.fixture(name: "平台費", calculation: .fixedAmount)
        let edited = FeeItemInfo.fixture(name: "平台手續費", calculation: .fixedAmount)
        let existing = FeeItemInfo.fixture(name: "平台手續費", calculation: .rate)
        let orderSources = [
            OrderSourceInfo.fixture(
                name: "IG",
                fees: [FeeItemValue(feeItemName: "平台手續費", value: 1)]
            ),
            OrderSourceInfo.fixture(
                name: "蝦皮",
                fees: [FeeItemValue(feeItemName: "平台費", value: 30)],
                acceptedPaymentMethods: [
                    AcceptedPaymentMethod(
                        paymentMethodName: "信用卡",
                        fees: [FeeItemValue(feeItemName: "平台手續費", value: 1)]
                    ),
                ]
            ),
        ]

        // When
        let blockers = FeeItemRules.mergeBlockers(
            renamed: original,
            edited: edited,
            existing: existing,
            in: orderSources
        )

        // Then
        #expect(blockers == ["蝦皮", "IG"])
    }

    /// 驗證三筆費用項目的算法都相同時，即使被引用也可以合併
    @Test
    func mergeBlockers_算法都相同_回傳空陣列() {
        // Given
        let original = FeeItemInfo.fixture(name: "平台費", calculation: .rate)
        let edited = FeeItemInfo.fixture(name: "平台手續費", calculation: .rate)
        let existing = FeeItemInfo.fixture(name: "平台手續費", calculation: .rate)
        let orderSources = [
            OrderSourceInfo.fixture(
                name: "蝦皮",
                fees: [FeeItemValue(feeItemName: "平台手續費", value: 1)]
            ),
        ]

        // When
        let blockers = FeeItemRules.mergeBlockers(
            renamed: original,
            edited: edited,
            existing: existing,
            in: orderSources
        )

        // Then
        #expect(blockers == [])
    }

    /// 驗證兩邊算法不同但都沒有被任何訂單來源引用時，可以合併
    @Test
    func mergeBlockers_算法不同但沒有被引用_回傳空陣列() {
        // Given
        let original = FeeItemInfo.fixture(name: "平台費", calculation: .fixedAmount)
        let edited = FeeItemInfo.fixture(name: "平台手續費", calculation: .fixedAmount)
        let existing = FeeItemInfo.fixture(name: "平台手續費", calculation: .rate)
        let orderSources = [OrderSourceInfo.fixture(name: "蝦皮")]

        // When
        let blockers = FeeItemRules.mergeBlockers(
            renamed: original,
            edited: edited,
            existing: existing,
            in: orderSources
        )

        // Then
        #expect(blockers == [])
    }
}

// MARK: - Nested Types

extension FeeItemRulesTests {

    /// 一筆費用項目值檢查的測試資料
    struct ViolationExample: Sendable {

        /// 要檢查的費用項目
        let feeItem: FeeItemInfo

        /// 預期的違規原因；合法時為 `nil`
        let expectedViolation: FeeItemViolation?
    }
}
