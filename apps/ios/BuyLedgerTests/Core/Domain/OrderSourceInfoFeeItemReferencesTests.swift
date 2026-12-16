//
//  OrderSourceInfoFeeItemReferencesTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/11/18.
//

import Foundation
import Testing

@testable import BuyLedger

/// `OrderSourceInfo` 的單元測試，涵蓋費用項目改名時訂單來源設定引用的改寫，以及刪除時引用的移除
struct OrderSourceInfoFeeItemReferencesTests {

    // MARK: - Properties

    /// 平台費改名為平台手續費時，同一個費用清單內兩者並存的兩種排列，都保留既有名稱的位置與數值
    private static let coexistingExamples: [CoexistingExample] = [
        CoexistingExample(
            fees: [
                FeeItemValue(feeItemName: "平台費", value: 1),
                FeeItemValue(feeItemName: "平台手續費", value: 5),
            ],
            expectedFees: [FeeItemValue(feeItemName: "平台手續費", value: 5)]
        ),
        CoexistingExample(
            fees: [
                FeeItemValue(feeItemName: "運費", value: 2),
                FeeItemValue(feeItemName: "平台手續費", value: 5),
                FeeItemValue(feeItemName: "平台費", value: 1),
            ],
            expectedFees: [
                FeeItemValue(feeItemName: "運費", value: 2),
                FeeItemValue(feeItemName: "平台手續費", value: 5),
            ]
        ),
    ]

    /// 驗證只有自身費用引用舊名稱時，改成新名稱，位置與數值不變
    @Test
    func renamingFeeItem_只有舊名稱在自身費用_改成新名稱且位置與數值不變() {
        // Given
        let orderSource = OrderSourceInfo.fixture(
            name: "蝦皮",
            fees: [
                FeeItemValue(feeItemName: "運費", value: 2),
                FeeItemValue(feeItemName: "平台費", value: 5),
                FeeItemValue(feeItemName: "包材費", value: 3),
            ]
        )

        // When
        let renamed = orderSource.renamingFeeItem(from: "平台費", to: "平台手續費")

        // Then
        #expect(
            renamed == OrderSourceInfo.fixture(
                name: "蝦皮",
                fees: [
                    FeeItemValue(feeItemName: "運費", value: 2),
                    FeeItemValue(feeItemName: "平台手續費", value: 5),
                    FeeItemValue(feeItemName: "包材費", value: 3),
                ]
            )
        )
    }

    /// 驗證每個接受的付款方式的費用都引用舊名稱時，各自改成新名稱，付款方式與其他費用不動
    @Test
    func renamingFeeItem_多個組合都有舊名稱_各自改成新名稱() {
        // Given
        let orderSource = OrderSourceInfo.fixture(
            name: "蝦皮",
            acceptedPaymentMethods: [
                AcceptedPaymentMethod(
                    paymentMethodName: "信用卡",
                    fees: [FeeItemValue(feeItemName: "平台費", value: 1)]
                ),
                AcceptedPaymentMethod(
                    paymentMethodName: "蝦皮錢包",
                    fees: [
                        FeeItemValue(feeItemName: "運費", value: 2),
                        FeeItemValue(feeItemName: "平台費", value: 3),
                    ]
                ),
            ]
        )

        // When
        let renamed = orderSource.renamingFeeItem(from: "平台費", to: "平台手續費")

        // Then
        #expect(
            renamed == OrderSourceInfo.fixture(
                name: "蝦皮",
                acceptedPaymentMethods: [
                    AcceptedPaymentMethod(
                        paymentMethodName: "信用卡",
                        fees: [FeeItemValue(feeItemName: "平台手續費", value: 1)]
                    ),
                    AcceptedPaymentMethod(
                        paymentMethodName: "蝦皮錢包",
                        fees: [
                            FeeItemValue(feeItemName: "運費", value: 2),
                            FeeItemValue(feeItemName: "平台手續費", value: 3),
                        ]
                    ),
                ]
            )
        )
    }

    // spectra-scenario: lookup-management / Merging fee items keeps the existing name's placement within an order source
    /// 驗證舊名與新名分別在不同付款方式的組合時，各組合都保留原本的數值
    @Test
    func renamingFeeItem_舊名與新名分屬不同付款方式_兩個組合都保留() {
        // Given
        let orderSource = OrderSourceInfo.fixture(
            name: "蝦皮",
            acceptedPaymentMethods: [
                AcceptedPaymentMethod(
                    paymentMethodName: "信用卡",
                    fees: [FeeItemValue(feeItemName: "平台費", value: 1)]
                ),
                AcceptedPaymentMethod(
                    paymentMethodName: "蝦皮錢包",
                    fees: [FeeItemValue(feeItemName: "平台手續費", value: 5)]
                ),
            ]
        )

        // When
        let renamed = orderSource.renamingFeeItem(from: "平台費", to: "平台手續費")

        // Then
        #expect(
            renamed.acceptedPaymentMethods == [
                AcceptedPaymentMethod(
                    paymentMethodName: "信用卡",
                    fees: [FeeItemValue(feeItemName: "平台手續費", value: 1)]
                ),
                AcceptedPaymentMethod(
                    paymentMethodName: "蝦皮錢包",
                    fees: [FeeItemValue(feeItemName: "平台手續費", value: 5)]
                ),
            ]
        )
        #expect(renamed.fees == [])
        #expect(renamed.name == "蝦皮")
    }

    /// 驗證同一個費用清單內舊名稱與新名稱並存時，保留既有名稱的位置與數值，捨棄被改名那筆
    ///
    /// - Parameter example: 兩者並存的自身費用清單與預期改寫後的清單
    @Test(arguments: OrderSourceInfoFeeItemReferencesTests.coexistingExamples)
    func renamingFeeItem_同一清單並存_保留既有名稱的位置與數值(example: CoexistingExample) {
        // Given
        let orderSource = OrderSourceInfo.fixture(name: "蝦皮", fees: example.fees)

        // When
        let renamed = orderSource.renamingFeeItem(from: "平台費", to: "平台手續費")

        // Then
        #expect(renamed == OrderSourceInfo.fixture(name: "蝦皮", fees: example.expectedFees))
    }

    /// 驗證自身費用有舊名稱、某個組合有新名稱時，保留組合上的新名稱，自身費用的舊名稱被移除
    @Test
    func renamingFeeItem_自身費用有舊名稱且組合有新名稱_保留組合的並移除自身的() {
        // Given
        let orderSource = OrderSourceInfo.fixture(
            name: "蝦皮",
            fees: [FeeItemValue(feeItemName: "平台費", value: 1)],
            acceptedPaymentMethods: [
                AcceptedPaymentMethod(
                    paymentMethodName: "信用卡",
                    fees: [FeeItemValue(feeItemName: "平台手續費", value: 5)]
                ),
            ]
        )

        // When
        let renamed = orderSource.renamingFeeItem(from: "平台費", to: "平台手續費")

        // Then
        #expect(
            renamed == OrderSourceInfo.fixture(
                name: "蝦皮",
                fees: [],
                acceptedPaymentMethods: [
                    AcceptedPaymentMethod(
                        paymentMethodName: "信用卡",
                        fees: [FeeItemValue(feeItemName: "平台手續費", value: 5)]
                    ),
                ]
            )
        )
    }

    /// 驗證自身費用有新名稱、某個組合有舊名稱時，保留自身費用的新名稱，組合上的舊名稱被移除
    @Test
    func renamingFeeItem_自身費用有新名稱且組合有舊名稱_保留自身的並移除組合的() {
        // Given
        let orderSource = OrderSourceInfo.fixture(
            name: "蝦皮",
            fees: [FeeItemValue(feeItemName: "平台手續費", value: 5)],
            acceptedPaymentMethods: [
                AcceptedPaymentMethod(
                    paymentMethodName: "信用卡",
                    fees: [FeeItemValue(feeItemName: "平台費", value: 1)]
                ),
            ]
        )

        // When
        let renamed = orderSource.renamingFeeItem(from: "平台費", to: "平台手續費")

        // Then
        #expect(
            renamed == OrderSourceInfo.fixture(
                name: "蝦皮",
                fees: [FeeItemValue(feeItemName: "平台手續費", value: 5)],
                acceptedPaymentMethods: [
                    AcceptedPaymentMethod(paymentMethodName: "信用卡", fees: []),
                ]
            )
        )
    }

    /// 驗證訂單來源沒有引用舊名稱時，原樣回傳
    @Test
    func renamingFeeItem_沒有引用舊名稱_原樣回傳() {
        // Given
        let orderSource = OrderSourceInfo.fixture(
            name: "蝦皮",
            fees: [FeeItemValue(feeItemName: "運費", value: 2)],
            acceptedPaymentMethods: [
                AcceptedPaymentMethod(
                    paymentMethodName: "信用卡",
                    fees: [FeeItemValue(feeItemName: "包材費", value: 3)]
                ),
            ]
        )

        // When
        let renamed = orderSource.renamingFeeItem(from: "平台費", to: "平台手續費")

        // Then
        #expect(renamed == orderSource)
    }

    /// 驗證刪除費用項目時，自身費用與每個接受的付款方式的費用都移除該名稱，付款方式本身與其他費用保留
    @Test
    func removingFeeItem_自身費用與多個組合都有該名稱_全部移除且接受的付款方式保留() {
        // Given
        let orderSource = OrderSourceInfo.fixture(
            name: "蝦皮",
            fees: [
                FeeItemValue(feeItemName: "包材費", value: 30),
                FeeItemValue(feeItemName: "運費", value: 2),
            ],
            acceptedPaymentMethods: [
                AcceptedPaymentMethod(
                    paymentMethodName: "信用卡",
                    fees: [FeeItemValue(feeItemName: "包材費", value: 10)]
                ),
                AcceptedPaymentMethod(
                    paymentMethodName: "蝦皮錢包",
                    fees: [
                        FeeItemValue(feeItemName: "金流手續費", value: 1),
                        FeeItemValue(feeItemName: "包材費", value: 20),
                    ]
                ),
            ]
        )

        // When
        let removed = orderSource.removingFeeItem(named: "包材費")

        // Then
        #expect(
            removed == OrderSourceInfo.fixture(
                name: "蝦皮",
                fees: [FeeItemValue(feeItemName: "運費", value: 2)],
                acceptedPaymentMethods: [
                    AcceptedPaymentMethod(paymentMethodName: "信用卡", fees: []),
                    AcceptedPaymentMethod(
                        paymentMethodName: "蝦皮錢包",
                        fees: [FeeItemValue(feeItemName: "金流手續費", value: 1)]
                    ),
                ]
            )
        )
    }

    /// 驗證訂單來源沒有引用被刪除的費用項目時，原樣回傳
    @Test
    func removingFeeItem_沒有引用_原樣回傳() {
        // Given
        let orderSource = OrderSourceInfo.fixture(
            name: "蝦皮",
            fees: [FeeItemValue(feeItemName: "運費", value: 2)]
        )

        // When
        let removed = orderSource.removingFeeItem(named: "包材費")

        // Then
        #expect(removed == orderSource)
    }
}

// MARK: - Nested Types

extension OrderSourceInfoFeeItemReferencesTests {

    /// 一組舊名稱與新名稱並存的費用清單與預期改寫結果
    struct CoexistingExample: Sendable {

        /// 改寫前的自身費用清單
        let fees: [FeeItemValue]

        /// 預期改寫後的自身費用清單
        let expectedFees: [FeeItemValue]
    }
}
