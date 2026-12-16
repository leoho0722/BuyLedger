//
//  PaymentMethodManagementFeatureFormsTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/11/17.
//

import ComposableArchitecture
import Testing

@testable import BuyLedger

/// `PaymentMethodManagementFeature` 的單元測試，以 TestStore 逐步驗證付款方式編輯表單的開啟、名稱檢查與旗標查詢
struct PaymentMethodManagementFeatureFormsTests {

    /// 驗證付款方式編輯表單送出只含空白與換行的名稱時，表單保持開啟且仍對應原付款方式
    @Test
    @MainActor
    func destination_付款方式名稱空白_表單保持開啟() async {
        await LookupCatalog.withIsolatedStorage {
            // Given
            var state = PaymentMethodManagementFeature.State()
            state.$catalog.withLock {
                $0.paymentMethods = [PaymentMethodInfo(name: "信用卡", flags: .none)]
            }
            state.destination = .editPaymentMethod(
                PaymentMethodEditFormFeature.State(originalName: "信用卡", flags: .none)
            )
            let store = TestStore(initialState: state) {
                PaymentMethodManagementFeature()
            }

            // When
            await store.send(
                .destination(
                    .presented(
                        .editPaymentMethod(.view(.saveButtonTapped(name: " \n ", flags: .none)))
                    )
                )
            )

            // Then
            #expect(
                store.state.destination
                    == .editPaymentMethod(
                        PaymentMethodEditFormFeature.State(originalName: "信用卡", flags: .none)
                    )
            )
            await store.finish()
        }
    }

    /// 驗證目錄有同名付款方式時，點擊編輯帶入的是第一筆的付款方式旗標，不是後面的同名項目
    @Test
    @MainActor
    func editButtonTapped_多筆付款方式同名_使用第一筆旗標() async {
        await LookupCatalog.withIsolatedStorage {
            // Given
            let firstFlags = PaymentMethodFlags(
                isCardless: true,
                isBankTransfer: false,
                isCashOnDelivery: false
            )
            let secondFlags = PaymentMethodFlags(
                isCardless: false,
                isBankTransfer: true,
                isCashOnDelivery: false
            )
            let state = PaymentMethodManagementFeature.State()
            state.$catalog.withLock {
                $0.paymentMethods = [
                    PaymentMethodInfo(name: "匯款", flags: firstFlags),
                    PaymentMethodInfo(name: "匯款", flags: secondFlags),
                ]
            }
            let store = TestStore(initialState: state) {
                PaymentMethodManagementFeature()
            }

            // When
            await store.send(.view(.editButtonTapped(name: "匯款"))) {
                $0.destination = .editPaymentMethod(
                    PaymentMethodEditFormFeature.State(originalName: "匯款", flags: firstFlags)
                )
            }

            // Then
            #expect(
                store.state.destination
                    == .editPaymentMethod(
                        PaymentMethodEditFormFeature.State(originalName: "匯款", flags: firstFlags)
                    )
            )
            await store.finish()
        }
    }

    /// 驗證 `classification(for:)` 查付款方式時取第一筆同名項目的旗標，找不到名稱時沒有旗標
    ///
    /// - Parameter example: 查詢名稱、目錄內容與預期旗標
    @Test(arguments: PaymentMethodClassificationExample.examples)
    @MainActor
    func classification_重複名稱或查無名稱_取第一筆同名旗標或無旗標(example: PaymentMethodClassificationExample) async {
        await LookupCatalog.withIsolatedStorage {
            // Given
            let state = PaymentMethodManagementFeature.State()
            state.$catalog.withLock {
                $0.paymentMethods = example.paymentMethods
            }

            // When
            let classification = state.classification(for: example.name)

            // Then
            #expect(classification == example.expectedFlags)
        }
    }
}

// MARK: - Nested Types

extension PaymentMethodManagementFeatureFormsTests {

    /// `classification(for:)` 的測試案例，每筆描述一組查詢名稱、付款方式目錄與預期旗標
    struct PaymentMethodClassificationExample: Sendable {

        /// 同名付款方式取第一筆、查無名稱沒有旗標的兩組測試案例
        static let examples = [
            Self(
                expectedFlags: PaymentMethodFlags(
                    isCardless: true,
                    isBankTransfer: false,
                    isCashOnDelivery: false
                ),
                name: "匯款",
                paymentMethods: [
                    PaymentMethodInfo(
                        name: "匯款",
                        flags: PaymentMethodFlags(
                            isCardless: true,
                            isBankTransfer: false,
                            isCashOnDelivery: false
                        )
                    ),
                    PaymentMethodInfo(
                        name: "匯款",
                        flags: PaymentMethodFlags(
                            isCardless: false,
                            isBankTransfer: true,
                            isCashOnDelivery: false
                        )
                    ),
                ]
            ),
            Self(expectedFlags: .none, name: "匯款", paymentMethods: []),
        ]

        /// 預期回傳的付款方式旗標
        let expectedFlags: PaymentMethodFlags

        /// 查詢時使用的名稱
        let name: String

        /// 查詢前的付款方式目錄
        let paymentMethods: [PaymentMethodInfo]
    }
}
