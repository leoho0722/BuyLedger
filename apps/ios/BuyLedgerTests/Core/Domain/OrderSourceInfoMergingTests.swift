//
//  OrderSourceInfoMergingTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/11/18.
//

import Foundation
import Testing

@testable import BuyLedger

/// `OrderSourceInfo` 的單元測試，涵蓋訂單來源改名合併時兩份設定的聯集與衝突規則
struct OrderSourceInfoMergingTests {

    // MARK: - Properties

    /// 自身費用與組合跨位置衝突的三種情況，保留既有名稱那邊的位置與數值，捨棄被併入那邊的
    private static let crossPositionExamples: [CrossPositionExample] = [
        CrossPositionExample(
            existing: OrderSourceInfo.fixture(
                name: "蝦皮",
                fees: [FeeItemValue(feeItemName: "平台手續費", value: 5)]
            ),
            renamed: OrderSourceInfo.fixture(
                name: "蝦皮商城",
                acceptedPaymentMethods: [
                    AcceptedPaymentMethod(
                        paymentMethodName: "信用卡",
                        fees: [FeeItemValue(feeItemName: "平台手續費", value: 1)]
                    ),
                ]
            ),
            expected: OrderSourceInfo.fixture(
                name: "蝦皮",
                fees: [FeeItemValue(feeItemName: "平台手續費", value: 5)],
                acceptedPaymentMethods: [
                    AcceptedPaymentMethod(paymentMethodName: "信用卡", fees: []),
                ]
            )
        ),
        CrossPositionExample(
            existing: OrderSourceInfo.fixture(
                name: "蝦皮",
                acceptedPaymentMethods: [
                    AcceptedPaymentMethod(
                        paymentMethodName: "信用卡",
                        fees: [FeeItemValue(feeItemName: "平台手續費", value: 2)]
                    ),
                ]
            ),
            renamed: OrderSourceInfo.fixture(
                name: "蝦皮商城",
                fees: [FeeItemValue(feeItemName: "平台手續費", value: 6)]
            ),
            expected: OrderSourceInfo.fixture(
                name: "蝦皮",
                fees: [],
                acceptedPaymentMethods: [
                    AcceptedPaymentMethod(
                        paymentMethodName: "信用卡",
                        fees: [FeeItemValue(feeItemName: "平台手續費", value: 2)]
                    ),
                ]
            )
        ),
        CrossPositionExample(
            existing: OrderSourceInfo.fixture(
                name: "蝦皮",
                fees: [FeeItemValue(feeItemName: "平台手續費", value: 5)]
            ),
            renamed: OrderSourceInfo.fixture(
                name: "蝦皮商城",
                acceptedPaymentMethods: [
                    AcceptedPaymentMethod(
                        paymentMethodName: "蝦皮錢包",
                        fees: [
                            FeeItemValue(feeItemName: "平台手續費", value: 1),
                            FeeItemValue(feeItemName: "包材費", value: 10),
                        ]
                    ),
                ]
            ),
            expected: OrderSourceInfo.fixture(
                name: "蝦皮",
                fees: [FeeItemValue(feeItemName: "平台手續費", value: 5)],
                acceptedPaymentMethods: [
                    AcceptedPaymentMethod(
                        paymentMethodName: "蝦皮錢包",
                        fees: [FeeItemValue(feeItemName: "包材費", value: 10)]
                    ),
                ]
            )
        ),
    ]

    /// 驗證兩邊各有自身費用與接受的付款方式時取聯集，兩邊都有的費用以既有名稱的數值為準
    @Test
    func merging_兩邊都有設定_取聯集且衝突以既有名稱為準() {
        // Given
        let existing = OrderSourceInfo.fixture(
            name: "蝦皮",
            fees: [FeeItemValue(feeItemName: "平台手續費", value: 5)],
            acceptedPaymentMethods: [
                AcceptedPaymentMethod(
                    paymentMethodName: "信用卡",
                    fees: [FeeItemValue(feeItemName: "金流手續費", value: 2)]
                ),
            ]
        )
        let renamed = OrderSourceInfo.fixture(
            name: "蝦皮商城",
            fees: [FeeItemValue(feeItemName: "平台手續費", value: 6)],
            acceptedPaymentMethods: [
                AcceptedPaymentMethod(
                    paymentMethodName: "信用卡",
                    fees: [FeeItemValue(feeItemName: "金流手續費", value: 3)]
                ),
                AcceptedPaymentMethod(
                    paymentMethodName: "蝦皮錢包",
                    fees: [FeeItemValue(feeItemName: "金流手續費", value: 1)]
                ),
            ]
        )

        // When
        let merged = existing.merging(renamed)

        // Then
        #expect(
            merged == OrderSourceInfo.fixture(
                name: "蝦皮",
                fees: [FeeItemValue(feeItemName: "平台手續費", value: 5)],
                acceptedPaymentMethods: [
                    AcceptedPaymentMethod(
                        paymentMethodName: "信用卡",
                        fees: [FeeItemValue(feeItemName: "金流手續費", value: 2)]
                    ),
                    AcceptedPaymentMethod(
                        paymentMethodName: "蝦皮錢包",
                        fees: [FeeItemValue(feeItemName: "金流手續費", value: 1)]
                    ),
                ]
            )
        )
    }

    /// 驗證兩邊都接受同一付款方式時，底下的費用逐筆聯集：既有那邊有的保留其數值，缺的補上被併入那邊的
    @Test
    func merging_兩邊接受同一付款方式_費用逐筆聯集() {
        // Given
        let existing = OrderSourceInfo.fixture(
            name: "蝦皮",
            acceptedPaymentMethods: [
                AcceptedPaymentMethod(
                    paymentMethodName: "信用卡",
                    fees: [FeeItemValue(feeItemName: "金流手續費", value: 2)]
                ),
            ]
        )
        let renamed = OrderSourceInfo.fixture(
            name: "蝦皮商城",
            acceptedPaymentMethods: [
                AcceptedPaymentMethod(
                    paymentMethodName: "信用卡",
                    fees: [
                        FeeItemValue(feeItemName: "金流手續費", value: 3),
                        FeeItemValue(feeItemName: "包材費", value: 10),
                    ]
                ),
            ]
        )

        // When
        let merged = existing.merging(renamed)

        // Then
        #expect(
            merged == OrderSourceInfo.fixture(
                name: "蝦皮",
                acceptedPaymentMethods: [
                    AcceptedPaymentMethod(
                        paymentMethodName: "信用卡",
                        fees: [
                            FeeItemValue(feeItemName: "金流手續費", value: 2),
                            FeeItemValue(feeItemName: "包材費", value: 10),
                        ]
                    ),
                ]
            )
        )
    }

    /// 驗證結果的順序：既有那邊的項目維持原順序，被併入那邊多出的項目依其順序接在後面，重複項不改位置
    @Test
    func merging_兩邊項目不同_既有項目維持原順序且新增項目接在後面() {
        // Given
        let existing = OrderSourceInfo.fixture(
            name: "蝦皮",
            fees: [
                FeeItemValue(feeItemName: "平台手續費", value: 5),
                FeeItemValue(feeItemName: "包材費", value: 10),
            ],
            acceptedPaymentMethods: [
                AcceptedPaymentMethod(paymentMethodName: "信用卡", fees: []),
                AcceptedPaymentMethod(paymentMethodName: "刷卡", fees: []),
            ]
        )
        let renamed = OrderSourceInfo.fixture(
            name: "蝦皮商城",
            fees: [
                FeeItemValue(feeItemName: "運費補貼", value: 3),
                FeeItemValue(feeItemName: "平台手續費", value: 9),
            ],
            acceptedPaymentMethods: [
                AcceptedPaymentMethod(paymentMethodName: "蝦皮錢包", fees: []),
                AcceptedPaymentMethod(paymentMethodName: "信用卡", fees: []),
            ]
        )

        // When
        let merged = existing.merging(renamed)

        // Then
        #expect(
            merged == OrderSourceInfo.fixture(
                name: "蝦皮",
                fees: [
                    FeeItemValue(feeItemName: "平台手續費", value: 5),
                    FeeItemValue(feeItemName: "包材費", value: 10),
                    FeeItemValue(feeItemName: "運費補貼", value: 3),
                ],
                acceptedPaymentMethods: [
                    AcceptedPaymentMethod(paymentMethodName: "信用卡", fees: []),
                    AcceptedPaymentMethod(paymentMethodName: "刷卡", fees: []),
                    AcceptedPaymentMethod(paymentMethodName: "蝦皮錢包", fees: []),
                ]
            )
        )
    }

    /// 驗證同一費用項目一邊在自身費用、另一邊在組合底下時，保留既有名稱那邊的位置與數值，捨棄被併入那邊的
    ///
    /// - Parameter example: 既有的訂單來源、被改名的訂單來源與預期合併後的設定
    @Test(arguments: OrderSourceInfoMergingTests.crossPositionExamples)
    func merging_同一費用項目跨位置_保留既有名稱那邊的位置與數值(example: CrossPositionExample) {
        // Given
        let existing = example.existing
        let renamed = example.renamed

        // When
        let merged = existing.merging(renamed)

        // Then
        #expect(merged == example.expected)
    }

    /// 驗證既有名稱在另一個付款方式底下有同一費用項目時，被併入那邊的組合可以各自保留同一費用項目
    @Test
    func merging_既有與被併入的不同組合各有同一費用項目_兩邊都保留() {
        // Given
        let existing = OrderSourceInfo.fixture(
            name: "蝦皮",
            acceptedPaymentMethods: [
                AcceptedPaymentMethod(
                    paymentMethodName: "信用卡",
                    fees: [FeeItemValue(feeItemName: "金流手續費", value: 5)]
                ),
            ]
        )
        let renamed = OrderSourceInfo.fixture(
            name: "蝦皮商城",
            acceptedPaymentMethods: [
                AcceptedPaymentMethod(
                    paymentMethodName: "蝦皮錢包",
                    fees: [FeeItemValue(feeItemName: "金流手續費", value: 1)]
                ),
            ]
        )

        // When
        let merged = existing.merging(renamed)

        // Then
        #expect(
            merged == OrderSourceInfo.fixture(
                name: "蝦皮",
                acceptedPaymentMethods: [
                    AcceptedPaymentMethod(
                        paymentMethodName: "信用卡",
                        fees: [FeeItemValue(feeItemName: "金流手續費", value: 5)]
                    ),
                    AcceptedPaymentMethod(
                        paymentMethodName: "蝦皮錢包",
                        fees: [FeeItemValue(feeItemName: "金流手續費", value: 1)]
                    ),
                ]
            )
        )
    }

    /// 驗證被併入那邊沒有任何設定時，合併結果等於既有名稱那筆
    @Test
    func merging_被併入的沒有設定_回傳既有名稱那筆() {
        // Given
        let existing = OrderSourceInfo.fixture(
            name: "蝦皮",
            fees: [FeeItemValue(feeItemName: "平台手續費", value: 5)],
            acceptedPaymentMethods: [AcceptedPaymentMethod(paymentMethodName: "信用卡", fees: [])]
        )
        let renamed = OrderSourceInfo.fixture(name: "蝦皮商城")

        // When
        let merged = existing.merging(renamed)

        // Then
        #expect(merged == existing)
    }
}

// MARK: - Nested Types

extension OrderSourceInfoMergingTests {

    /// 一組跨位置衝突的合併測試資料
    struct CrossPositionExample: Sendable {

        /// 既有名稱的訂單來源與設定
        let existing: OrderSourceInfo

        /// 被改名並併入的訂單來源與設定
        let renamed: OrderSourceInfo

        /// 預期合併後的訂單來源，名稱為既有名稱
        let expected: OrderSourceInfo
    }
}
