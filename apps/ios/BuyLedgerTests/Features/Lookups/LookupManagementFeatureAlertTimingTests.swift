//
//  LookupManagementFeatureAlertTimingTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/9/24.
//

import ComposableArchitecture
import Foundation
import Testing

@testable import BuyLedger

/// `LookupManagementFeature` 的單元測試，以 TestStore 逐步驗證表單關閉前後，寫入失敗通知與確認框的呈現時機
@MainActor
struct LookupManagementFeatureAlertTimingTests {

    // spectra-scenario: lookup-management / A notice that is ready while the form is closing appears after the form closes
    /// 驗證新增失敗先回覆、表單關閉後，才把先前暫存的新增失敗通知放進通知狀態
    @Test
    func formSheetDismissed_新增失敗先回覆_關閉後呈現通知() async {
        await LookupCatalog.withIsolatedStorage {
            // Given
            var initialState = LookupManagementFeature.State(kind: .category)
            initialState.queue.isFormSheetDismissing = true
            initialState.queue.pendingNotice = .add
            let store = TestStore(initialState: initialState) {
                LookupManagementFeature()
            }

            // When
            await store.send(.view(.formSheetDismissed)) {
                $0.queue.isFormSheetDismissing = false
                $0.queue.pendingNotice = nil
                $0.notice = LookupManagementFeatureTestSupport.writeFailureAlert(
                    message: "orders.lookup.message.itemAddedTry"
                )
            }

            // Then
            #expect(store.state.queue.isFormSheetDismissing == false)
            #expect(
                store.state.notice
                    == LookupManagementFeatureTestSupport.writeFailureAlert(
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
            let initialState = LookupManagementFeature.State(kind: .category)
            let error = PersistenceError.saveFailed(
                underlying: TestDependencies.makeUnderlyingError(message: "boom")
            )
            let store = TestStore(initialState: initialState) {
                LookupManagementFeature()
            }

            // When
            await store.send(.addResponse(.failure(error))) {
                $0.notice = LookupManagementFeatureTestSupport.writeFailureAlert(
                    message: "orders.lookup.message.itemAddedTry"
                )
            }

            // Then
            #expect(
                store.state.notice
                    == LookupManagementFeatureTestSupport.writeFailureAlert(
                        message: "orders.lookup.message.itemAddedTry"
                    )
            )
            #expect(store.state.destination == nil)
            #expect(store.state.queue.pendingNotice == nil)
            await store.finish()
        }
    }

    /// 驗證刪除失敗提示仍顯示時，新增失敗會丟棄而不寫入暫存
    @Test
    func addResponse_通知顯示中收到新通知_保留原通知() async {
        await LookupCatalog.withIsolatedStorage {
            // Given
            let deleteNotice = LookupManagementFeatureTestSupport.writeFailureAlert(
                message: "orders.lookup.message.itemDeletedTry"
            )
            var initialState = LookupManagementFeature.State(kind: .category)
            initialState.notice = deleteNotice
            let error = PersistenceError.saveFailed(
                underlying: TestDependencies.makeUnderlyingError(message: "boom")
            )
            let store = TestStore(initialState: initialState) {
                LookupManagementFeature()
            }

            // When
            await store.send(.addResponse(.failure(error)))

            // Then
            #expect(store.state.notice == deleteNotice)
            #expect(store.state.queue.pendingNotice == nil)
        }
    }

    // spectra-scenario: lookup-management / A notice that is ready while the form is closing appears after the form closes
    /// 驗證表單關閉中收到新增失敗時，先暫存到 `queue.pendingNotice`，不立即呈現
    @Test
    func addResponse_表單關閉中_暫存新增失敗通知() async {
        await LookupCatalog.withIsolatedStorage {
            // Given
            var initialState = LookupManagementFeature.State(kind: .category)
            initialState.queue.isFormSheetDismissing = true
            initialState.$catalog.withLock {
                $0.categories = ["服飾"]
            }
            let error = PersistenceError.saveFailed(
                underlying: TestDependencies.makeUnderlyingError(message: "boom")
            )
            let store = TestStore(initialState: initialState) {
                LookupManagementFeature()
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
            #expect(store.state.items == ["服飾"])
            await store.finish()
        }
    }

    // spectra-scenario: lookup-management / A notice that is ready while the form is closing appears after the form closes
    // spectra-scenario: lookup-management / A notice that is ready while the form is closing appears after the form closes / an add that the store rejects immediately
    /// 驗證類別為「服飾」且寫入立即失敗時，送出「失敗類別」後表單先關閉，關閉完成後才呈現新增失敗通知，清單維持「服飾」
    ///
    /// - Note: 送出與失敗回覆要經 reducer 與 effect 才會成立，因此在前置以 `send`／`receive` 建立並斷言表單先關閉
    @Test
    func formSheetDismissed_新增寫入立即失敗_關閉完成後才呈現通知() async {
        await LookupCatalog.withIsolatedStorage {
            // Given
            var state = LookupManagementFeature.State(kind: .category)
            state.$catalog.withLock {
                $0.categories = ["服飾"]
            }
            state.destination = .add(LookupAddFormFeature.State(hasClassification: false))
            let underlyingError = TestDependencies.makeUnderlyingError(message: "boom")
            let expectedAlert = LookupManagementFeatureTestSupport.writeFailureAlert(
                message: "orders.lookup.message.itemAddedTry"
            )
            let rejectingAdd: LookupService.AddItem = { _, _ throws(PersistenceError) in
                throw .saveFailed(underlying: underlyingError)
            }
            let store = TestStore(initialState: state) {
                LookupManagementFeature()
            } withDependencies: {
                $0.lookupService.addItem = rejectingAdd
            }
            await store.send(
                .destination(.presented(.add(.view(.saveButtonTapped(name: "失敗類別", flags: .none)))))
            )
            await store.receive(\.destination.presented.add.delegate.saved) {
                $0.destination = nil
                $0.queue.isFormSheetDismissing = true
            }
            await store.receive(\.addResponse.failure) {
                $0.queue.pendingNotice = .add
            }

            // When
            await store.send(.view(.formSheetDismissed)) {
                $0.queue.isFormSheetDismissing = false
                $0.queue.pendingNotice = nil
                $0.notice = expectedAlert
            }

            // Then
            #expect(store.state.notice == expectedAlert)
            #expect(store.state.destination == nil)
            #expect(store.state.items == ["服飾"])
            await store.finish()
        }
    }

    /// 驗證取消表單時保留暫存的刪除失敗提示，等表單關閉動畫結束才呈現
    @Test
    func destination_取消表單且有暫存通知_等表單關閉() async {
        await LookupCatalog.withIsolatedStorage {
            // Given
            var initialState = LookupManagementFeature.State(kind: .category)
            initialState.destination = .add(LookupAddFormFeature.State(hasClassification: false))
            initialState.queue.pendingNotice = .delete
            let store = TestStore(initialState: initialState) {
                LookupManagementFeature()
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

    /// 驗證舊表單的關閉回呼晚到時，保留新開的改名表單與待呈現的刪除失敗通知
    @Test
    func formSheetDismissed_已開另一個表單_保留暫存通知() async {
        await LookupCatalog.withIsolatedStorage {
            // Given
            let renameState = LookupRenameFormFeature.State(originalName: "服飾")
            var initialState = LookupManagementFeature.State(kind: .category)
            initialState.destination = .rename(renameState)
            initialState.queue.isFormSheetDismissing = true
            initialState.queue.pendingNotice = .delete
            let store = TestStore(initialState: initialState) {
                LookupManagementFeature()
            }

            // When
            await store.send(.view(.formSheetDismissed)) {
                $0.queue.isFormSheetDismissing = false
            }

            // Then
            #expect(store.state.destination == .rename(renameState))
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
            var initialState = LookupManagementFeature.State(kind: .category)
            initialState.$catalog.withLock {
                $0.categories = ["服飾", "美妝"]
            }
            initialState.destination = LookupManagementFeatureTestSupport.deleteConfirmationAlert(
                name: "美妝"
            )
            let error = PersistenceError.saveFailed(
                underlying: TestDependencies.makeUnderlyingError(message: "boom")
            )
            let store = TestStore(initialState: initialState) {
                LookupManagementFeature()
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
                    == LookupManagementFeatureTestSupport.deleteConfirmationAlert(name: "美妝")
            )
            #expect(store.state.items == ["服飾", "美妝"])
            await store.finish()
        }
    }

    /// 驗證確認框關閉且已有暫存的刪除失敗通知時，清空目的地後把通知放進通知狀態
    @Test
    func destination_確認框關閉且有暫存_放進通知狀態() async {
        await LookupCatalog.withIsolatedStorage {
            // Given
            var initialState = LookupManagementFeature.State(kind: .category)
            initialState.$catalog.withLock {
                $0.categories = ["服飾", "美妝"]
            }
            initialState.destination = LookupManagementFeatureTestSupport.deleteConfirmationAlert(
                name: "美妝"
            )
            initialState.queue.pendingNotice = .delete
            let store = TestStore(initialState: initialState) {
                LookupManagementFeature()
            }

            // When
            await store.send(.destination(.dismiss)) {
                $0.destination = nil
                $0.queue.pendingNotice = nil
                $0.notice = LookupManagementFeatureTestSupport.writeFailureAlert(
                    message: "orders.lookup.message.itemDeletedTry"
                )
            }

            // Then
            #expect(store.state.destination == nil)
            #expect(store.state.queue.pendingNotice == nil)
            #expect(
                store.state.notice
                    == LookupManagementFeatureTestSupport.writeFailureAlert(
                        message: "orders.lookup.message.itemDeletedTry"
                    )
            )
            #expect(store.state.queue.isFormSheetDismissing == false)
            await store.finish()
        }
    }
}
