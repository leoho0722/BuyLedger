//
//  OrderSourceConfigurationRulesTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/11/18.
//

import Foundation
import Testing

@testable import BuyLedger

/// `OrderSourceConfigurationRules` 的單元測試，涵蓋訂單來源設定的不變式與數值的合法範圍
struct OrderSourceConfigurationRulesTests {

    // MARK: - Properties

    /// 符合不變式與違反其中一條的訂單來源設定，每筆只違反一條
    private static let examples: [ConfigurationExample] = [
        ConfigurationExample(
            orderSource: OrderSourceInfo.fixture(name: "蝦皮"),
            expectedViolation: nil
        ),
        ConfigurationExample(
            orderSource: OrderSourceInfo.fixture(
                name: "蝦皮",
                fees: [
                    FeeItemValue(feeItemName: "平台手續費", value: 0),
                    FeeItemValue(feeItemName: "包材費", value: 0),
                ]
            ),
            expectedViolation: nil
        ),
        ConfigurationExample(
            orderSource: OrderSourceInfo.fixture(
                name: "蝦皮",
                fees: [FeeItemValue(feeItemName: "平台手續費", value: 1)]
            ),
            expectedViolation: nil
        ),
        ConfigurationExample(
            orderSource: OrderSourceInfo.fixture(
                name: "蝦皮",
                fees: [FeeItemValue(feeItemName: "平台手續費", value: 1)],
                acceptedPaymentMethods: [
                    AcceptedPaymentMethod(
                        paymentMethodName: "信用卡",
                        fees: [
                            FeeItemValue(feeItemName: "金流手續費", value: Decimal.literal("0.02")),
                        ]
                    ),
                    AcceptedPaymentMethod(
                        paymentMethodName: "蝦皮錢包",
                        fees: [
                            FeeItemValue(feeItemName: "金流手續費", value: Decimal.literal("0.01")),
                        ]
                    ),
                ]
            ),
            expectedViolation: nil
        ),
        ConfigurationExample(
            orderSource: OrderSourceInfo.fixture(
                name: "蝦皮",
                fees: [FeeItemValue(feeItemName: "平台手續費", value: 1)],
                acceptedPaymentMethods: [
                    AcceptedPaymentMethod(
                        paymentMethodName: "信用卡",
                        fees: [FeeItemValue(feeItemName: "平台手續費", value: 1)]
                    ),
                ]
            ),
            expectedViolation: .feeItemOnSourceAndPaymentMethod(feeItemName: "平台手續費")
        ),
        ConfigurationExample(
            orderSource: OrderSourceInfo.fixture(
                name: "蝦皮",
                fees: [
                    FeeItemValue(feeItemName: "平台手續費", value: 1),
                    FeeItemValue(feeItemName: "平台手續費", value: 2),
                ]
            ),
            expectedViolation: .duplicateFeeItem(feeItemName: "平台手續費")
        ),
        ConfigurationExample(
            orderSource: OrderSourceInfo.fixture(
                name: "蝦皮",
                acceptedPaymentMethods: [
                    AcceptedPaymentMethod(
                        paymentMethodName: "信用卡",
                        fees: [
                            FeeItemValue(feeItemName: "金流手續費", value: 1),
                            FeeItemValue(feeItemName: "金流手續費", value: 2),
                        ]
                    ),
                ]
            ),
            expectedViolation: .duplicateFeeItem(feeItemName: "金流手續費")
        ),
        ConfigurationExample(
            orderSource: OrderSourceInfo.fixture(
                name: "蝦皮",
                acceptedPaymentMethods: [
                    AcceptedPaymentMethod(paymentMethodName: "信用卡", fees: []),
                    AcceptedPaymentMethod(paymentMethodName: "信用卡", fees: []),
                ]
            ),
            expectedViolation: .duplicateAcceptedPaymentMethod(paymentMethodName: "信用卡")
        ),
        ConfigurationExample(
            orderSource: OrderSourceInfo.fixture(
                name: "蝦皮",
                fees: [FeeItemValue(feeItemName: "不存在的費用", value: 1)]
            ),
            expectedViolation: .unknownFeeItem(feeItemName: "不存在的費用")
        ),
        ConfigurationExample(
            orderSource: OrderSourceInfo.fixture(
                name: "蝦皮",
                acceptedPaymentMethods: [
                    AcceptedPaymentMethod(
                        paymentMethodName: "信用卡",
                        fees: [FeeItemValue(feeItemName: "不存在的費用", value: 1)]
                    ),
                ]
            ),
            expectedViolation: .unknownFeeItem(feeItemName: "不存在的費用")
        ),
        ConfigurationExample(
            orderSource: OrderSourceInfo.fixture(
                name: "蝦皮",
                acceptedPaymentMethods: [
                    AcceptedPaymentMethod(paymentMethodName: "不存在的付款方式", fees: []),
                ]
            ),
            expectedViolation: .unknownPaymentMethod(paymentMethodName: "不存在的付款方式")
        ),
        ConfigurationExample(
            orderSource: OrderSourceInfo.fixture(
                name: "蝦皮",
                fees: [
                    FeeItemValue(feeItemName: "平台手續費", value: Decimal.literal("1.5")),
                ]
            ),
            expectedViolation: .invalidValue(feeItemName: "平台手續費")
        ),
        ConfigurationExample(
            orderSource: OrderSourceInfo.fixture(
                name: "蝦皮",
                fees: [
                    FeeItemValue(feeItemName: "平台手續費", value: Decimal.literal("-0.1")),
                ]
            ),
            expectedViolation: .invalidValue(feeItemName: "平台手續費")
        ),
        ConfigurationExample(
            orderSource: OrderSourceInfo.fixture(
                name: "蝦皮",
                fees: [FeeItemValue(feeItemName: "包材費", value: -1)]
            ),
            expectedViolation: .invalidValue(feeItemName: "包材費")
        ),
    ]

    /// 驗證訂單來源的設定：不同組合可各設同一費用項目；同一費用項目不可同時在自身費用與組合、
    /// 清單內不可重複、只能引用存在的費用項目與付款方式、數值依該費用項目的計算方式限定範圍
    ///
    /// - Parameter example: 要檢查的訂單來源設定與預期的違規原因，符合時為 `nil`
    @Test(arguments: OrderSourceConfigurationRulesTests.examples)
    func violation_訂單來源設定_回傳違反的不變式或nil(example: ConfigurationExample) {
        // Given
        let feeItems = [
            FeeItemInfo.fixture(name: "平台手續費", calculation: .rate),
            FeeItemInfo.fixture(name: "金流手續費", calculation: .rate),
            FeeItemInfo.fixture(name: "包材費", calculation: .fixedAmount),
        ]
        let paymentMethods = [
            PaymentMethodInfo(name: "信用卡", flags: .none),
            PaymentMethodInfo(name: "蝦皮錢包", flags: .none),
        ]
        let orderSource = example.orderSource

        // When
        let violation = OrderSourceConfigurationRules.violation(
            of: orderSource,
            feeItems: feeItems,
            paymentMethods: paymentMethods
        )

        // Then
        #expect(violation == example.expectedViolation)
    }
}

// MARK: - Nested Types

extension OrderSourceConfigurationRulesTests {

    /// 一筆訂單來源設定檢查的測試資料
    struct ConfigurationExample: Sendable {

        /// 要檢查的訂單來源與設定
        let orderSource: OrderSourceInfo

        /// 預期的違規原因；符合不變式時為 `nil`
        let expectedViolation: OrderSourceConfigurationViolation?
    }
}
