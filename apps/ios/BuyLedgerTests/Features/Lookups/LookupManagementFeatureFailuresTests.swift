//
//  LookupManagementFeatureFailuresTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/9/24.
//

import ComposableArchitecture
import Foundation
import Testing

@testable import BuyLedger

/// `LookupManagementFeature` 的單元測試，以 TestStore 逐步驗證寫入或載入失敗時保留資料並呈現提示
@MainActor
struct LookupManagementFeatureFailuresTests {

    // spectra-scenario: lookup-management / A failed operation leaves the list unchanged and shows a one-time notice
    // spectra-scenario: lookup-management / A failed operation leaves the list unchanged and shows a one-time notice / failure notices per operation
    // spectra-scenario: lookup-management / Dismissing a failure notice clears it
    /// 驗證新增失敗的提示在表單關閉後才呈現，之後再次新增成功時，表單關閉不會重複呈現該提示
    ///
    /// - Note: 直接設定空提示無法代表曾經顯示過失敗通知，因此前置保留失敗、關閉提示與再次成功的完整流程
    @Test
    func formSheetDismissed_新增失敗後再次成功_通知不再出現() async {
        await LookupCatalog.withIsolatedStorage {
            // Given
            var state = LookupManagementFeature.State(kind: .category)
            state.$catalog.withLock {
                $0.categories = ["服飾"]
            }
            state.destination = .add(LookupAddFormFeature.State(hasClassification: false))
            let observedKinds = LockIsolated<[LookupKind]>([])
            let writtenNames = LockIsolated<[String]>([])
            let returnedCatalog = LookupCatalog(categories: ["手工藝品", "服飾"])
            let underlyingError = TestDependencies.makeUnderlyingError(message: "boom")
            let expectedAlert = LookupManagementFeatureTestSupport.writeFailureAlert(
                message: "orders.lookup.message.itemAddedTry"
            )
            let failingThenSuccessfulAdd: LookupService.AddItem = { kind, addition throws(PersistenceError) in
                observedKinds.withValue {
                    $0.append(kind)
                }
                let attempt = writtenNames.withValue {
                    $0.append(addition.name)
                    return $0.count
                }
                if attempt == 1 {
                    throw .saveFailed(underlying: underlyingError)
                }
                return returnedCatalog
            }
            let store = TestStore(initialState: state) {
                LookupManagementFeature()
            } withDependencies: {
                $0.lookupService.addItem = failingThenSuccessfulAdd
            }
            await store.send(
                .destination(.presented(.add(.view(.saveButtonTapped(name: "手工藝品", flags: .none)))))
            )
            await store.receive(\.destination.presented.add.delegate.saved) {
                $0.destination = nil
                $0.queue.isFormSheetDismissing = true
            }
            await store.receive(\.addResponse.failure) {
                $0.queue.pendingNotice = .add
            }
            await store.send(.view(.formSheetDismissed)) {
                $0.queue.isFormSheetDismissing = false
                $0.queue.pendingNotice = nil
                $0.notice = expectedAlert
            }
            await store.send(.notice(.dismiss)) {
                $0.notice = nil
            }
            await store.send(.view(.addButtonTapped)) {
                $0.destination = .add(LookupAddFormFeature.State(hasClassification: false))
            }
            await store.send(
                .destination(.presented(.add(.view(.saveButtonTapped(name: "手工藝品", flags: .none)))))
            )
            await store.receive(\.destination.presented.add.delegate.saved) {
                $0.destination = nil
                $0.queue.isFormSheetDismissing = true
                $0.$catalog.withLock {
                    $0.categories = ["手工藝品", "服飾"]
                }
            }
            await store.receive(\.addResponse.success, returnedCatalog)

            // When
            await store.send(.view(.formSheetDismissed)) {
                $0.queue.isFormSheetDismissing = false
            }

            // Then
            #expect(store.state.queue.isFormSheetDismissing == false)
            #expect(observedKinds.value == [.category, .category])
            #expect(writtenNames.value == ["手工藝品", "手工藝品"])
            #expect(store.state.destination == nil)
            #expect(store.state.items == ["手工藝品", "服飾"])
            await store.finish()
        }
    }

    // spectra-scenario: lookup-management / A failing catalog read fails the write
    // spectra-scenario: lookup-management / A failed operation leaves the list unchanged and shows a one-time notice
    // spectra-scenario: lookup-management / A failed operation leaves the list unchanged and shows a one-time notice / failure notices per operation
    /// 驗證確認刪除後寫入失敗時，項目保留在清單中、呈現寫入失敗的提示，且不標記為載入失敗
    @Test
    func destination_刪除寫入失敗_保留項目並呈現通知() async {
        await LookupCatalog.withIsolatedStorage {
            // Given
            var state = LookupManagementFeature.State(kind: .category)
            state.$catalog.withLock {
                $0.categories = ["服飾"]
            }
            state.destination = LookupManagementFeatureTestSupport.deleteConfirmationAlert(
                name: "服飾"
            )
            let observedKinds = LockIsolated<[LookupKind]>([])
            let removeCalls = LockIsolated<[String]>([])
            let underlyingError = TestDependencies.makeUnderlyingError(message: "boom")
            let expectedAlert = LookupManagementFeatureTestSupport.writeFailureAlert(
                message: "orders.lookup.message.itemDeletedTry"
            )
            let failingRemove: LookupService.RemoveItem = { kind, name throws(PersistenceError) in
                observedKinds.withValue {
                    $0.append(kind)
                }
                removeCalls.withValue {
                    $0.append(name)
                }
                throw .saveFailed(underlying: underlyingError)
            }
            let store = TestStore(initialState: state) {
                LookupManagementFeature()
            } withDependencies: {
                $0.lookupService.removeItem = failingRemove
            }

            // When
            await store.send(.destination(.presented(.alert(.confirmDelete(name: "服飾"))))) {
                $0.destination = nil
            }

            // Then
            await store.receive(\.deleteResponse.failure) {
                $0.notice = expectedAlert
            }
            #expect(store.state.destination == nil)
            #expect(observedKinds.value == [.category])
            #expect(removeCalls.value == ["服飾"])
            #expect(store.state.items == ["服飾"])
            #expect(store.state.hasLoadFailed == false)
            await store.finish()
        }
    }

    /// 驗證刪除寫入失敗的通知關閉後，再點另一項刪除時仍會呈現該項的確認框
    @Test
    func deleteButtonTapped_通知關閉後再點另一項刪除_重新呈現確認框() async {
        await LookupCatalog.withIsolatedStorage {
            // Given
            var state = LookupManagementFeature.State(kind: .category)
            state.$catalog.withLock {
                $0.categories = ["服飾", "美妝"]
            }
            state.destination = LookupManagementFeatureTestSupport.deleteConfirmationAlert(
                name: "服飾"
            )
            let underlyingError = TestDependencies.makeUnderlyingError(message: "boom")
            let failingRemove: LookupService.RemoveItem = { _, _ throws(PersistenceError) in
                throw .saveFailed(underlying: underlyingError)
            }
            let store = TestStore(initialState: state) {
                LookupManagementFeature()
            } withDependencies: {
                $0.lookupService.removeItem = failingRemove
            }
            await store.send(.destination(.presented(.alert(.confirmDelete(name: "服飾"))))) {
                $0.destination = nil
            }
            await store.receive(\.deleteResponse.failure) {
                $0.notice = LookupManagementFeatureTestSupport.writeFailureAlert(
                    message: "orders.lookup.message.itemDeletedTry"
                )
            }
            await store.send(.notice(.dismiss)) {
                $0.notice = nil
            }

            // When
            await store.send(.view(.deleteButtonTapped(name: "美妝"))) {
                $0.destination = LookupManagementFeatureTestSupport.deleteConfirmationAlert(
                    name: "美妝"
                )
            }

            // Then
            #expect(store.state.items == ["服飾", "美妝"])
            #expect(store.state.hasLoadFailed == false)
            await store.finish()
        }
    }

    // spectra-scenario: lookup-management / A failing catalog read fails the write
    // spectra-scenario: lookup-management / A failed operation leaves the list unchanged and shows a one-time notice
    // spectra-scenario: lookup-management / A rename writes the stored lookup and the stored orders in one transaction
    // spectra-scenario: lookup-management / A notice that is ready while the form is closing appears after the form closes
    /// 驗證改名寫入失敗時，清單保留原名稱且不標記為載入失敗，失敗提示先暫存在 `pendingNotice`，表單關閉前不呈現
    @Test
    func destination_重新命名寫入失敗_保留項目並暫存通知() async {
        await LookupCatalog.withIsolatedStorage {
            // Given
            var state = LookupManagementFeature.State(kind: .category)
            state.$catalog.withLock {
                $0.categories = ["服飾"]
            }
            state.destination = .rename(LookupRenameFormFeature.State(originalName: "服飾"))
            let rename = LookupItemRename(oldName: "服飾", newName: "衣著")
            let observedKinds = LockIsolated<[LookupKind]>([])
            let renameCalls = LockIsolated<[LookupItemRename]>([])
            let underlyingError = TestDependencies.makeUnderlyingError(message: "boom")
            let failingRename: LookupService.RenameItem = { kind, itemRename throws(PersistenceError) in
                observedKinds.withValue {
                    $0.append(kind)
                }
                renameCalls.withValue {
                    $0.append(itemRename)
                }
                throw .saveFailed(underlying: underlyingError)
            }
            let store = TestStore(initialState: state) {
                LookupManagementFeature()
            } withDependencies: {
                $0.lookupService.renameItem = failingRename
            }

            // When
            await store.send(
                .destination(.presented(.rename(.view(.saveButtonTapped(name: "衣著")))))
            )

            // Then
            await store.receive(\.destination.presented.rename.delegate.saved) {
                $0.destination = nil
                $0.queue.isFormSheetDismissing = true
            }
            await store.receive(\.renameResponse.failure) {
                $0.queue.pendingNotice = .rename
            }
            #expect(store.state.queue.pendingNotice == .rename)
            #expect(store.state.destination == nil)
            #expect(store.state.items == ["服飾"])
            #expect(store.state.hasLoadFailed == false)
            #expect(observedKinds.value == [.category])
            #expect(renameCalls.value == [rename])
            await store.finish()
        }
    }

    // spectra-scenario: lookup-management / The initial load failure stays above the list
    /// 驗證任一種類的主檔載入失敗時，保留原有項目並標記為載入失敗，且不視為已載入
    ///
    /// - Parameter kind: 要載入的主檔種類
    @Test(arguments: LookupManagedKind.allCases)
    func task_指定查詢種類載入失敗_保留舊項目(kind: LookupManagedKind) async {
        await LookupCatalog.withIsolatedStorage {
            // Given
            let state = LookupManagementFeature.State(kind: kind)
            state.$catalog.withLock {
                switch kind {
                case .category:
                    $0.categories = ["舊項目"]

                case .reconciliationStatus:
                    $0.reconciliationStatuses = ["舊項目"]
                }
            }
            let reads = LockIsolated(0)
            let store = TestStore(initialState: state) {
                LookupManagementFeature()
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

    /// 驗證只有其他種類讀取失敗時，自己的種類照常載入並標記為已載入，不顯示載入失敗
    @Test
    func task_其他種類讀取失敗_自己的種類照常載入() async {
        await LookupCatalog.withIsolatedStorage {
            // Given
            let store = TestStore(initialState: LookupManagementFeature.State(kind: .category)) {
                LookupManagementFeature()
            } withDependencies: {
                $0.lookupService.fetchCatalog = {
                    LookupCatalogReadResult(
                        catalog: LookupCatalog(categories: ["服飾"]),
                        failedKinds: [.paymentMethod]
                    )
                }
            }

            // When
            await store.send(.view(.task))

            // Then
            await store.receive(\.itemsResponse) {
                $0.hasLoaded = true
                $0.$catalog.withLock {
                    $0.categories = ["服飾"]
                }
            }
            #expect(store.state.hasLoadFailed == false)
            #expect(store.state.items == ["服飾"])
            await store.finish()
        }
    }
}
