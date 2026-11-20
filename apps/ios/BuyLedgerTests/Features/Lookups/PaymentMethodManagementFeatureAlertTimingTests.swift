//
//  PaymentMethodManagementFeatureAlertTimingTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/11/17.
//

import ComposableArchitecture
import Foundation
import Testing

@testable import BuyLedger

/// `PaymentMethodManagementFeature` 的單元測試，以 TestStore 逐步驗證表單關閉前後，寫入失敗通知與確認框的呈現時機
@MainActor
struct PaymentMethodManagementFeatureAlertTimingTests {

    // spectra-scenario: lookup-management / A notice that is ready while the form is closing appears after the form closes
    /// 驗證表單關閉後先呈現回溯更正確認框，暫存的新增失敗通知留到確認框關閉
    @Test
    func formSheetDismissed_同時有回溯確認與暫存通知_優先呈現確認() async {
        await LookupCatalog.withIsolatedStorage {
            // Given
            let newFlags = PaymentMethodFlags(
                isCardless: true,
                isBankTransfer: false,
                isCashOnDelivery: false
            )
            var initialState = PaymentMethodManagementFeature.State()
            initialState.queue.isFormSheetDismissing = true
            initialState.queue.pendingNotice = .add
            initialState.correction.pendingRequest = PaymentMethodCorrectionFeature.Request(
                originalName: "現金",
                newName: "新名稱",
                flags: newFlags,
                hasChangedFlags: true
            )
            initialState.pendingAlert = PaymentMethodManagementFeatureTestSupport
                .paymentMethodConfirmationAlert(count: 1)
            let store = TestStore(initialState: initialState) {
                PaymentMethodManagementFeature()
            }

            // When
            await store.send(.view(.formSheetDismissed)) {
                $0.queue.isFormSheetDismissing = false
                $0.pendingAlert = nil
                $0.destination = PaymentMethodManagementFeatureTestSupport
                    .paymentMethodConfirmationAlert(count: 1)
            }

            // Then
            #expect(store.state.queue.isFormSheetDismissing == false)
            #expect(store.state.pendingAlert == nil)
            #expect(store.state.queue.pendingNotice == .add)
            #expect(store.state.notice == nil)
            #expect(
                store.state.destination
                    == PaymentMethodManagementFeatureTestSupport
                        .paymentMethodConfirmationAlert(count: 1)
            )
            await store.finish()
        }
    }

    /// 驗證取消表單時保留暫存的刪除失敗提示，等表單關閉動畫結束才呈現
    @Test
    func destination_取消表單且有暫存通知_等表單關閉() async {
        await LookupCatalog.withIsolatedStorage {
            // Given
            var initialState = PaymentMethodManagementFeature.State()
            initialState.destination = .editPaymentMethod(
                PaymentMethodEditFormFeature.State(originalName: "現金", flags: .none)
            )
            initialState.queue.pendingNotice = .delete
            let store = TestStore(initialState: initialState) {
                PaymentMethodManagementFeature()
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

    // spectra-scenario: lookup-management / A notice that is ready while the form is closing appears after the form closes
    /// 驗證表單關閉中收到新增失敗時，先暫存到 `queue.pendingNotice`，不立即呈現
    @Test
    func addResponse_表單關閉中_暫存新增失敗通知() async {
        await LookupCatalog.withIsolatedStorage {
            // Given
            var initialState = PaymentMethodManagementFeature.State()
            initialState.queue.isFormSheetDismissing = true
            initialState.$catalog.withLock {
                $0.paymentMethods = [PaymentMethodInfo(name: "信用卡", flags: .none)]
            }
            let error = PersistenceError.saveFailed(
                underlying: TestDependencies.makeUnderlyingError(message: "boom")
            )
            let store = TestStore(initialState: initialState) {
                PaymentMethodManagementFeature()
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
            #expect(store.state.items == ["信用卡"])
            await store.finish()
        }
    }

    // spectra-scenario: lookup-management / A notice that is ready while the form is closing appears after the form closes
    /// 驗證表單已先關閉時收到新增失敗，立即放進通知狀態，不暫存也不佔用目的地
    @Test
    func addResponse_表單已先關閉_立即呈現新增失敗通知() async {
        await LookupCatalog.withIsolatedStorage {
            // Given
            let error = PersistenceError.saveFailed(
                underlying: TestDependencies.makeUnderlyingError(message: "boom")
            )
            let store = TestStore(initialState: PaymentMethodManagementFeature.State()) {
                PaymentMethodManagementFeature()
            }

            // When
            await store.send(.addResponse(.failure(error))) {
                $0.notice = PaymentMethodManagementFeatureTestSupport.writeFailureAlert(
                    message: "orders.lookup.message.itemAddedTry"
                )
            }

            // Then
            #expect(store.state.destination == nil)
            #expect(store.state.queue.pendingNotice == nil)
            await store.finish()
        }
    }
}
