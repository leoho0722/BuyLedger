//
//  PaymentMethodManagementFeatureFailuresTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/11/17.
//

import ComposableArchitecture
import Foundation
import Testing

@testable import BuyLedger

/// `PaymentMethodManagementFeature` 的單元測試，以 TestStore 逐步驗證寫入或載入失敗時保留資料並呈現提示
@MainActor
struct PaymentMethodManagementFeatureFailuresTests {

    // spectra-scenario: lookup-management / The initial load failure stays above the list
    /// 驗證付款方式主檔載入失敗時，保留原有項目並標記為載入失敗，且不視為已載入
    @Test
    func task_指定查詢種類載入失敗_保留舊項目() async {
        await LookupCatalog.withIsolatedStorage {
            // Given
            let state = PaymentMethodManagementFeature.State()
            state.$catalog.withLock {
                $0.paymentMethods = [PaymentMethodInfo(name: "舊項目", flags: .none)]
            }
            let reads = LockIsolated(0)
            let store = TestStore(initialState: state) {
                PaymentMethodManagementFeature()
            } withDependencies: {
                $0.lookupService.fetchCatalog = {
                    reads.withValue {
                        $0 += 1
                    }
                    return LookupCatalogReadResult(
                        catalog: LookupCatalog(),
                        failedKinds: Set(LookupCatalogKind.allCases)
                    )
                }
            }

            // When
            await store.send(.view(.task))

            // Then
            await store.receive(\.itemsResponse) {
                $0.hasLoadFailed = true
            }
            #expect(reads.value == 1)
            #expect(store.state.items == ["舊項目"])
            #expect(store.state.hasLoaded == false)
            await store.finish()
        }
    }

    /// 驗證只有其他種類讀取失敗時，付款方式照常載入並標記為已載入，不顯示載入失敗
    @Test
    func task_其他種類讀取失敗_自己的種類照常載入() async {
        await LookupCatalog.withIsolatedStorage {
            // Given
            let store = TestStore(initialState: PaymentMethodManagementFeature.State()) {
                PaymentMethodManagementFeature()
            } withDependencies: {
                $0.lookupService.fetchCatalog = {
                    LookupCatalogReadResult(
                        catalog: LookupCatalog(paymentMethods: [
                            PaymentMethodInfo(name: "信用卡", flags: .none),
                        ]),
                        failedKinds: [.category]
                    )
                }
            }

            // When
            await store.send(.view(.task))

            // Then
            await store.receive(\.itemsResponse) {
                $0.hasLoaded = true
                $0.$catalog.withLock {
                    $0.paymentMethods = [PaymentMethodInfo(name: "信用卡", flags: .none)]
                }
            }
            #expect(store.state.hasLoadFailed == false)
            #expect(store.state.items == ["信用卡"])
            await store.finish()
        }
    }

    // spectra-scenario: lookup-management / A failed operation leaves the list unchanged and shows a one-time notice
    /// 驗證確認刪除後寫入失敗時，付款方式保留在清單中、呈現寫入失敗的提示，且不標記為載入失敗
    @Test
    func destination_刪除寫入失敗_保留項目並呈現通知() async {
        await LookupCatalog.withIsolatedStorage {
            // Given
            var state = PaymentMethodManagementFeature.State()
            state.$catalog.withLock {
                $0.paymentMethods = [PaymentMethodInfo(name: "信用卡", flags: .none)]
            }
            state.destination = PaymentMethodManagementFeatureTestSupport.deleteConfirmationAlert(
                name: "信用卡"
            )
            let underlyingError = TestDependencies.makeUnderlyingError(message: "boom")
            let failingRemove: LookupService.RemoveItem = { _, _ throws(PersistenceError) in
                throw .saveFailed(underlying: underlyingError)
            }
            let store = TestStore(initialState: state) {
                PaymentMethodManagementFeature()
            } withDependencies: {
                $0.lookupService.removeItem = failingRemove
            }

            // When
            await store.send(.destination(.presented(.alert(.confirmDelete(name: "信用卡"))))) {
                $0.destination = nil
            }

            // Then
            await store.receive(\.deleteResponse.failure) {
                $0.notice = PaymentMethodManagementFeatureTestSupport.writeFailureAlert(
                    message: "orders.lookup.message.itemDeletedTry"
                )
            }
            #expect(store.state.items == ["信用卡"])
            #expect(store.state.hasLoadFailed == false)
            await store.finish()
        }
    }
}
