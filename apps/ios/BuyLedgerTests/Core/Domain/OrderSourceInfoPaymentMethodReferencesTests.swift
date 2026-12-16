//
//  OrderSourceInfoPaymentMethodReferencesTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/11/18.
//

import Foundation
import Testing

@testable import BuyLedger

/// `OrderSourceInfo` 的單元測試，涵蓋付款方式改名時接受清單的改寫，以及刪除時引用的移除
struct OrderSourceInfoPaymentMethodReferencesTests {

    /// 驗證只有舊名稱在接受清單時，改成新名稱，費用與位置不變
    @Test
    func renamingPaymentMethod_只有舊名稱在接受清單_改成新名稱且費用與位置不變() {
        // Given
        let orderSource = OrderSourceInfo.fixture(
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

        // When
        let renamed = orderSource.renamingPaymentMethod(from: "信用卡", to: "刷卡")

        // Then
        #expect(
            renamed == OrderSourceInfo.fixture(
                name: "蝦皮",
                fees: [FeeItemValue(feeItemName: "平台手續費", value: 5)],
                acceptedPaymentMethods: [
                    AcceptedPaymentMethod(
                        paymentMethodName: "刷卡",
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

    /// 驗證舊名稱在前、新名稱在後兩筆並存時，保留既有名稱那筆與它的費用，移除舊名稱那筆
    @Test
    func renamingPaymentMethod_舊名稱在前且新名稱已存在_保留既有名稱的費用並移除舊名稱() {
        // Given
        let orderSource = OrderSourceInfo.fixture(
            name: "蝦皮",
            acceptedPaymentMethods: [
                AcceptedPaymentMethod(
                    paymentMethodName: "信用卡",
                    fees: [FeeItemValue(feeItemName: "金流手續費", value: 2)]
                ),
                AcceptedPaymentMethod(paymentMethodName: "蝦皮錢包", fees: []),
                AcceptedPaymentMethod(
                    paymentMethodName: "刷卡",
                    fees: [FeeItemValue(feeItemName: "金流手續費", value: 9)]
                ),
            ]
        )

        // When
        let renamed = orderSource.renamingPaymentMethod(from: "信用卡", to: "刷卡")

        // Then
        #expect(
            renamed == OrderSourceInfo.fixture(
                name: "蝦皮",
                acceptedPaymentMethods: [
                    AcceptedPaymentMethod(paymentMethodName: "蝦皮錢包", fees: []),
                    AcceptedPaymentMethod(
                        paymentMethodName: "刷卡",
                        fees: [FeeItemValue(feeItemName: "金流手續費", value: 9)]
                    ),
                ]
            )
        )
    }

    /// 驗證新名稱在前、舊名稱在後兩筆並存時，同樣保留既有名稱那筆與它的費用
    @Test
    func renamingPaymentMethod_新名稱在前且舊名稱在後_保留既有名稱的費用並移除舊名稱() {
        // Given
        let orderSource = OrderSourceInfo.fixture(
            name: "蝦皮",
            acceptedPaymentMethods: [
                AcceptedPaymentMethod(
                    paymentMethodName: "刷卡",
                    fees: [FeeItemValue(feeItemName: "金流手續費", value: 9)]
                ),
                AcceptedPaymentMethod(
                    paymentMethodName: "信用卡",
                    fees: [FeeItemValue(feeItemName: "金流手續費", value: 2)]
                ),
            ]
        )

        // When
        let renamed = orderSource.renamingPaymentMethod(from: "信用卡", to: "刷卡")

        // Then
        #expect(
            renamed == OrderSourceInfo.fixture(
                name: "蝦皮",
                acceptedPaymentMethods: [
                    AcceptedPaymentMethod(
                        paymentMethodName: "刷卡",
                        fees: [FeeItemValue(feeItemName: "金流手續費", value: 9)]
                    ),
                ]
            )
        )
    }

    /// 驗證接受清單沒有舊名稱時，原樣回傳
    @Test
    func renamingPaymentMethod_沒有接受舊名稱_原樣回傳() {
        // Given
        let orderSource = OrderSourceInfo.fixture(
            name: "蝦皮",
            fees: [FeeItemValue(feeItemName: "平台手續費", value: 5)],
            acceptedPaymentMethods: [
                AcceptedPaymentMethod(paymentMethodName: "蝦皮錢包", fees: []),
            ]
        )

        // When
        let renamed = orderSource.renamingPaymentMethod(from: "信用卡", to: "刷卡")

        // Then
        #expect(renamed == orderSource)
    }

    /// 驗證刪除付款方式時，從接受清單移除該付款方式與它底下的費用，其他付款方式與自身費用保留
    @Test
    func removingPaymentMethod_接受清單有該付款方式_移除該筆且其他保留() {
        // Given
        let orderSource = OrderSourceInfo.fixture(
            name: "官網",
            fees: [FeeItemValue(feeItemName: "平台手續費", value: 5)],
            acceptedPaymentMethods: [
                AcceptedPaymentMethod(
                    paymentMethodName: "LINE Pay",
                    fees: [FeeItemValue(feeItemName: "金流手續費", value: 1)]
                ),
                AcceptedPaymentMethod(paymentMethodName: "信用卡", fees: []),
            ]
        )

        // When
        let removed = orderSource.removingPaymentMethod(named: "LINE Pay")

        // Then
        #expect(
            removed == OrderSourceInfo.fixture(
                name: "官網",
                fees: [FeeItemValue(feeItemName: "平台手續費", value: 5)],
                acceptedPaymentMethods: [
                    AcceptedPaymentMethod(paymentMethodName: "信用卡", fees: []),
                ]
            )
        )
    }

    /// 驗證接受清單沒有被刪除的付款方式時，原樣回傳
    @Test
    func removingPaymentMethod_沒有接受該付款方式_原樣回傳() {
        // Given
        let orderSource = OrderSourceInfo.fixture(
            name: "官網",
            acceptedPaymentMethods: [AcceptedPaymentMethod(paymentMethodName: "信用卡", fees: [])]
        )

        // When
        let removed = orderSource.removingPaymentMethod(named: "LINE Pay")

        // Then
        #expect(removed == orderSource)
    }
}
