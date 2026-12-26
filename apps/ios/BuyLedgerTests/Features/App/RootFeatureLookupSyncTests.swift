//
//  RootFeatureLookupSyncTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/10/3.
//

import ComposableArchitecture
import Foundation
import Testing

@testable import BuyLedger

/// `RootFeature` 的單元測試，以 `TestStore` 驗證訂單編輯中新增的類別與共用 Store 改動的主檔如何同步到其他畫面
@MainActor
@Suite(
    .dependencies(TestEnvironment.fixDateEnvironment),
    .dependencies(LedgerChangeClient.keepUnchanged)
)
struct RootFeatureLookupSyncTests {

    // spectra-scenario: app-layer-boundaries / Cross-feature work goes through the root feature
    /// 驗證訂單編輯中新增類別時，寫入執行前目錄尚無該項目，寫入成功後才同步到主檔目錄與表單
    @Test
    func orders_訂單編輯中新增分類_寫入成功後同步到目錄與表單() async {
        // Given
        let state = RootFeatureTestSupport.makeIsolatedRootState {
            var rootState = RootFeature.State()
            rootState.orders.presentation.destination = .edit(
                OrderEditFeature.State(id: UUID(0), currentDate: TestEnvironment.fixedNow)
            )
            return rootState
        }

        let catalog = state.more.catalog.$catalog
        let observedCategories = LockIsolated<[[String]]>([])
        let request = LookupAdditionRequest(
            id: UUID(0),
            kind: .category,
            name: "手工藝品",
            flags: .none
        )
        let store = TestStore(initialState: state) {
            RootFeature()
        } withDependencies: {
            $0.lookupService.addItem = { _, _ in
                observedCategories.withValue {
                    $0.append(catalog.wrappedValue.categories)
                }
                return LookupCatalog(categories: ["手工藝品"])
            }
        }

        // When
        await store.send(
            .orders(
                .presentation(
                    .destination(.presented(.edit(.pickers(.view(.addCategoryTapped("手工藝品"))))))
                )
            )
        )

        // Then
        await store.receive(
            \.orders.presentation.destination.presented.edit.pickers.delegate,
            .addOptionRequested(kind: .category, name: "手工藝品", flags: .none)
        ) {
            $0.more.catalog.$catalog.withLock {
                $0.categories = ["手工藝品"]
            }
        }
        await store.receive(
            \.orders.presentation.destination.presented.edit.delegate,
            .addOptionRequested(kind: .category, name: "手工藝品", flags: .none)
        )
        await store.receive(\.orders.presentation.delegate.optionAddRequested, request)
        await store.receive(\.orders.delegate.optionAddRequested, request)
        await store.receive(\.more.optionAdditionRequested, request)
        await store.receive(\.more.catalog.additionRequested, request)
        await store.receive(\.more.catalog.additionResponse)
        await store.receive(\.more.catalog.delegate, .additionCompleted(request, isStored: true))
        await store.receive(
            \.more.delegate,
            .optionAdditionCompleted(request: request, isStored: true)
        )
        await store.receive(
            \.orders.rootRequest,
            .optionAdditionCompleted(request, isStored: true)
        ) {
            $0.orders.presentation.destination?.modify(\.edit) {
                $0.pickers.options.categories = ["手工藝品"]
            }
            $0.orders.presentation.destination?.modify(\.edit) {
                $0.draft.categories = ["手工藝品"]
            }
        }
        #expect(store.state.more.catalog.catalog.categories == ["手工藝品"])
        #expect(observedCategories.value == [[]])
        await store.finish()
    }

    // spectra-scenario: lookup-management / Renaming reaches every consumer once the write succeeds
    // spectra-scenario: lookup-management / Renaming reaches every consumer once the write succeeds / renaming a category
    // spectra-scenario: lookup-management / A rename never leaves the old name reachable
    /// 驗證管理頁改名類別而帳本變更通知到達時，訂單、清單的篩選與訂單編輯的類別選項都只剩新名稱
    @Test
    func launch_類別改名後變更通知到達_訂單與選項都只剩新名稱() async {
        // Given
        let order = LedgerOrder.fixture(id: "A1", categories: ["美妝"])
        let renamedOrder = LedgerOrder.fixture(id: "A1", categories: ["彩妝保養"])
        let renamedCategories = ["服飾", "彩妝保養"]
        var initial = RootFeatureTestSupport.makeIsolatedRootState()
        initial.orders.load.$hasLoaded.withLock {
            $0 = true
        }
        initial.orders.load.$orders.withLock {
            $0 = [order]
        }
        initial.more.catalog.hasLoaded = true
        initial.more.catalog.$catalog.withLock {
            $0.categories = ["美妝", "服飾"]
        }
        let changes = FakeLedgerChanges()
        let ordersGate = WriteGate()
        let catalogGate = WriteGate()
        let store = TestStore(initialState: initial) {
            RootFeature()
        } withDependencies: {
            $0.ledgerChangeClient = changes.client
            $0.orderService.fetchOrders = {
                await ordersGate.wait()
                return [renamedOrder]
            }
            $0.lookupService.fetchCatalog = {
                await catalogGate.wait()
                return LookupCatalogReadResult(
                    catalog: LookupCatalog(categories: renamedCategories),
                    failedKinds: []
                )
            }
        }
        changes.advance()

        // When
        await store.send(.launch(.delegate(.ledgerChanged(sequence: 1))))
        await store.receive(\.orders.rootRequest.refresh)
        await store.receive(\.campaignLoad.refreshRequested)
        await store.receive(\.more.catalogRefreshRequested)
        await store.receive(\.orders.load.refreshRequested) {
            $0.orders.load.refreshGate.beginRead(sequence: 1)
        }
        await store.receive(\.more.catalog.refreshRequested) {
            $0.more.catalog.refreshGate.beginRead(sequence: 1)
        }
        ordersGate.open()
        await store.receive(\.orders.load.loadResponse) {
            $0.orders.load.$orders.withLock {
                $0 = [renamedOrder]
            }
        }
        await store.receive(\.orders.load.delegate.contentApplied)
        catalogGate.open()
        await store.receive(\.more.catalog.catalogResponse) {
            $0.more.catalog.$catalog.withLock {
                $0.categories = renamedCategories
            }
        }
        await store.finish()

        // Then
        let options = store.state.orders.makeEditOptions(
            now: TestEnvironment.fixedNow,
            calendar: TestEnvironment.fixedCalendar()
        )
        #expect(store.state.more.catalog.catalog.categories == renamedCategories)
        #expect(store.state.orders.orders.map(\.categories) == [["彩妝保養"]])
        #expect(Set(store.state.orders.list.availableCategories) == Set(renamedCategories))
        #expect(Set(options.categories) == Set(renamedCategories))
    }

    // spectra-scenario: lookup-management / Deleting removes the value from every consumer
    /// 驗證管理頁刪除類別而帳本變更通知到達時，重新讀取主檔目錄，訂單編輯的類別選項不再含它
    @Test
    func launch_帳本變更通知到達_重新讀取目錄並更新訂單編輯選項() async {
        // Given
        var initial = RootFeatureTestSupport.makeIsolatedRootState()
        initial.more.catalog.hasLoaded = true
        initial.more.catalog.$catalog.withLock {
            $0.categories = ["服飾", "待刪類別"]
        }
        let changes = FakeLedgerChanges()
        let gate = WriteGate()
        let store = TestStore(initialState: initial) {
            RootFeature()
        } withDependencies: {
            $0.ledgerChangeClient = changes.client
            $0.lookupService.fetchCatalog = {
                await gate.wait()
                return LookupCatalogReadResult(
                    catalog: LookupCatalog(categories: ["服飾"]),
                    failedKinds: []
                )
            }
        }
        let categoriesBeforeChange = store.state.orders.list.availableCategories
        changes.advance()

        // When
        await store.send(.launch(.delegate(.ledgerChanged(sequence: 1))))
        await store.receive(\.orders.rootRequest.refresh)
        await store.receive(\.campaignLoad.refreshRequested)
        await store.receive(\.more.catalogRefreshRequested)
        await store.receive(\.orders.load.refreshRequested)
        await store.receive(\.more.catalog.refreshRequested) {
            $0.more.catalog.refreshGate.beginRead(sequence: 1)
        }
        gate.open()

        // Then
        await store.receive(\.more.catalog.catalogResponse) {
            $0.more.catalog.$catalog.withLock {
                $0.categories = ["服飾"]
            }
        }
        await store.finish()
        let options = store.state.orders.makeEditOptions(
            now: TestEnvironment.fixedNow,
            calendar: TestEnvironment.fixedCalendar()
        )
        #expect(Set(categoriesBeforeChange) == ["服飾", "待刪類別"])
        #expect(options.categories == ["服飾"])
    }
}
