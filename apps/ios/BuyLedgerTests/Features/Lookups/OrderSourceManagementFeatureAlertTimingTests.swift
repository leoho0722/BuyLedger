//
//  OrderSourceManagementFeatureAlertTimingTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/11/18.
//

import ComposableArchitecture
import Foundation
import Testing

@testable import BuyLedger

/// `OrderSourceManagementFeature` 的單元測試，以 TestStore 逐步驗證表單關閉前後，寫入失敗通知與確認框的呈現時機
@MainActor
struct OrderSourceManagementFeatureAlertTimingTests {

    // spectra-scenario: lookup-management / A notice that is ready while the form is closing appears after the form closes
    /// 驗證新增失敗先回覆、表單關閉後，才把先前暫存的新增失敗通知放進通知狀態
    @Test
    func formSheetDismissed_新增失敗先回覆_關閉後呈現通知() async {
        await LookupCatalog.withIsolatedStorage {
            // Given
            var initialState = OrderSourceManagementFeature.State()
            initialState.queue.isFormSheetDismissing = true
            initialState.queue.pendingNotice = .add
            let store = TestStore(initialState: initialState) {
                OrderSourceManagementFeature()
            }

            // When
            await store.send(.view(.formSheetDismissed)) {
                $0.queue.isFormSheetDismissing = false
                $0.queue.pendingNotice = nil
                $0.notice = OrderSourceManagementFeatureTestSupport.writeFailureAlert(
                    message: "orders.lookup.message.itemAddedTry"
                )
            }

            // Then
            #expect(store.state.queue.isFormSheetDismissing == false)
            #expect(
                store.state.notice
                    == OrderSourceManagementFeatureTestSupport.writeFailureAlert(
                        message: "orders.lookup.message.itemAddedTry"
                    )
            )
            #expect(store.state.destination == nil)
            #expect(store.state.queue.pendingNotice == nil)
            await store.finish()
        }
    }

    // spectra-scenario: lookup-management / A notice that is ready while the form is closing appears after the form closes
    /// 驗證表單已先關閉時收到新增失敗，立即放進通知狀態，不暫存也不佔用目的地
    @Test
    func addResponse_表單已先關閉_立即呈現新增失敗通知() async {
        await LookupCatalog.withIsolatedStorage {
            // Given
            let initialState = OrderSourceManagementFeature.State()
            let error = PersistenceError.saveFailed(
                underlying: TestDependencies.makeUnderlyingError(message: "boom")
            )
            let store = TestStore(initialState: initialState) {
                OrderSourceManagementFeature()
            }

            // When
            await store.send(.addResponse(.failure(error))) {
                $0.notice = OrderSourceManagementFeatureTestSupport.writeFailureAlert(
                    message: "orders.lookup.message.itemAddedTry"
                )
            }

            // Then
            #expect(
                store.state.notice
                    == OrderSourceManagementFeatureTestSupport.writeFailureAlert(
                        message: "orders.lookup.message.itemAddedTry"
                    )
            )
            #expect(store.state.destination == nil)
            #expect(store.state.queue.pendingNotice == nil)
            await store.finish()
        }
    }

    // spectra-scenario: lookup-management / A notice that is ready while the form is closing appears after the form closes
    /// 驗證表單關閉中收到新增失敗時，先暫存到 `queue.pendingNotice`，不立即呈現
    @Test
    func addResponse_表單關閉中_暫存新增失敗通知() async {
        await LookupCatalog.withIsolatedStorage {
            // Given
            var initialState = OrderSourceManagementFeature.State()
            initialState.queue.isFormSheetDismissing = true
            initialState.$catalog.withLock {
                $0.orderSourceInfos = [.fixture(name: "蝦皮")]
            }
            let error = PersistenceError.saveFailed(
                underlying: TestDependencies.makeUnderlyingError(message: "boom")
            )
            let store = TestStore(initialState: initialState) {
                OrderSourceManagementFeature()
            }

            // When
            await store.send(.addResponse(.failure(error))) {
                $0.queue.pendingNotice = .add
            }

            // Then
            #expect(store.state.queue.isFormSheetDismissing)
            #expect(store.state.queue.pendingNotice == .add)
            #expect(store.state.notice == nil)
            #expect(store.state.destination == nil)
            #expect(store.state.items == ["蝦皮"])
            await store.finish()
        }
    }

    /// 驗證取消表單時保留暫存的刪除失敗提示，等表單關閉動畫結束才呈現
    @Test
    func destination_取消表單且有暫存通知_等表單關閉() async {
        await LookupCatalog.withIsolatedStorage {
            // Given
            var initialState = OrderSourceManagementFeature.State()
            initialState.destination = .add(LookupAddFormFeature.State(hasClassification: false))
            initialState.queue.pendingNotice = .delete
            let store = TestStore(initialState: initialState) {
                OrderSourceManagementFeature()
            }

            // When
            await store.send(.destination(.dismiss)) {
                $0.destination = nil
                $0.queue.isFormSheetDismissing = true
            }

            // Then
            #expect(store.state.destination == nil)
            #expect(store.state.queue.isFormSheetDismissing)
            #expect(store.state.queue.pendingNotice == .delete)
            #expect(store.state.notice == nil)
            await store.finish()
        }
    }

    /// 驗證刪除確認框仍開啟時收到刪除失敗，失敗通知先暫存，不設進通知狀態
    @Test
    func deleteResponse_確認框開啟中收到刪除失敗_暫存通知() async {
        await LookupCatalog.withIsolatedStorage {
            // Given
            var initialState = OrderSourceManagementFeature.State()
            initialState.$catalog.withLock {
                $0.orderSourceInfos = [.fixture(name: "蝦皮"), .fixture(name: "Instagram")]
            }
            initialState.destination = OrderSourceManagementFeatureTestSupport
                .deleteConfirmationAlert(name: "Instagram")
            let error = PersistenceError.saveFailed(
                underlying: TestDependencies.makeUnderlyingError(message: "boom")
            )
            let store = TestStore(initialState: initialState) {
                OrderSourceManagementFeature()
            }

            // When
            await store.send(.deleteResponse(.failure(error))) {
                $0.queue.pendingNotice = .delete
            }

            // Then
            #expect(store.state.notice == nil)
            #expect(store.state.queue.pendingNotice == .delete)
            #expect(
                store.state.destination
                    == OrderSourceManagementFeatureTestSupport
                    .deleteConfirmationAlert(name: "Instagram")
            )
            #expect(store.state.items == ["蝦皮", "Instagram"])
            await store.finish()
        }
    }

    /// 驗證確認框關閉且已有暫存的刪除失敗通知時，清空目的地後把通知放進通知狀態
    @Test
    func destination_確認框關閉且有暫存_放進通知狀態() async {
        await LookupCatalog.withIsolatedStorage {
            // Given
            var initialState = OrderSourceManagementFeature.State()
            initialState.$catalog.withLock {
                $0.orderSourceInfos = [.fixture(name: "蝦皮"), .fixture(name: "Instagram")]
            }
            initialState.destination = OrderSourceManagementFeatureTestSupport
                .deleteConfirmationAlert(name: "Instagram")
            initialState.queue.pendingNotice = .delete
            let store = TestStore(initialState: initialState) {
                OrderSourceManagementFeature()
            }

            // When
            await store.send(.destination(.dismiss)) {
                $0.destination = nil
                $0.queue.pendingNotice = nil
                $0.notice = OrderSourceManagementFeatureTestSupport.writeFailureAlert(
                    message: "orders.lookup.message.itemDeletedTry"
                )
            }

            // Then
            #expect(store.state.destination == nil)
            #expect(store.state.queue.pendingNotice == nil)
            #expect(
                store.state.notice
                    == OrderSourceManagementFeatureTestSupport.writeFailureAlert(
                        message: "orders.lookup.message.itemDeletedTry"
                    )
            )
            #expect(store.state.queue.isFormSheetDismissing == false)
            await store.finish()
        }
    }
}
