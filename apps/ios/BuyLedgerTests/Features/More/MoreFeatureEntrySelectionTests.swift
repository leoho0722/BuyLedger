//
//  MoreFeatureEntrySelectionTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/10/29.
//

import ComposableArchitecture
import Foundation
import Testing

@testable import BuyLedger

/// `MoreFeature` 的入口選取單元測試，以 TestStore 與狀態推導驗證同工具保留、不同工具替換、返回清空與目前入口
@MainActor
@Suite(.dependencies(LedgerChangeClient.keepUnchanged))
struct MoreFeatureEntrySelectionTests {

    /// 驗證已開啟匯率頁時選取報價頁，根目的地替換為報價頁且不殘留匯率頁
    @Test
    func entrySelected_已開啟其他工具_替換根目的地() async {
        // Given
        let fxFactory = MockFxStoreFactory()
        let quoteFactory = MockQuoteStoreFactory()
        var initial = MoreFeature.State(appVersion: "1.7.0")
        initial.path.append(.fx(MoreFeature.FxElement.State(handle: fxFactory.makeHandle())))
        let store = Self.makeStore(initial: initial, quoteStoreFactory: quoteFactory)

        // When
        await store.send(.view(.entrySelected(.quote))) {
            let handle = try #require(quoteFactory.handles.first)
            $0.path.removeAll()
            $0.path.append(.quote(MoreFeature.QuoteElement.State(handle: handle)))
        }

        // Then
        #expect(store.state.path.count == 1)
    }

    /// 驗證再次選取已開啟的匯率頁時，沿用同一個共用 Store 與堆疊元素識別值而不重建，輸入因此保留
    @Test
    func entrySelected_匯率頁已開啟_保留既有狀態不重建() async {
        // Given
        let factory = MockFxStoreFactory()
        let handle = factory.makeHandle()
        var initial = MoreFeature.State(appVersion: "1.7.0")
        initial.path.append(.fx(MoreFeature.FxElement.State(handle: handle)))
        let pathIDs = initial.path.ids
        let store = Self.makeStore(initial: initial, fxStoreFactory: factory)

        // When
        await store.send(.view(.entrySelected(.fx)))

        // Then
        #expect(store.state.path.ids == pathIDs)
        #expect(store.state.path.count == 1)
        #expect(store.state.path[id: 0, case: \.fx]?.handle == handle)
        #expect(factory.handles.count == 1)
    }

    /// 驗證設定頁已開啟時再次選取設定，保留既有設定頁的共用 Store 與堆疊元素識別值而不重建
    @Test
    func entrySelected_設定頁已開啟_保留既有設定頁不重建() async {
        // Given
        let factory = MockSettingsStoreFactory()
        var initial = MoreFeature.State(appVersion: "1.7.0")
        initial.path.append(factory.makeElement())
        let pathIDs = initial.path.ids
        let store = Self.makeStore(initial: initial)

        // When
        await store.send(.view(.entrySelected(.settings)))

        // Then
        #expect(store.state.path.ids == pathIDs)
        #expect(store.state.path.count == 1)
        #expect(store.state.path[id: 0, case: \.settings]?.handle == factory.handles.first)
        #expect(factory.handles.count == 1)
        #expect(factory.closeCounts == [0])
    }

    /// 驗證收合後以原生返回離開匯率頁時，`nil` 選取清空根目的地並回到入口清單
    @Test
    func entrySelected_傳入nil_清空根目的地() async {
        // Given
        let factory = MockFxStoreFactory()
        var initial = MoreFeature.State(appVersion: "1.7.0")
        initial.path.append(.fx(MoreFeature.FxElement.State(handle: factory.makeHandle())))
        let store = Self.makeStore(initial: initial)

        // When
        await store.send(.view(.entrySelected(nil))) {
            $0.path.removeAll()
        }

        // Then
        #expect(store.state.path.isEmpty)
    }

    /// 驗證已開啟付款方式主檔時選取商品類別主檔，根目的地替換為類別主檔
    @Test
    func entrySelected_已開啟其他主檔_替換為新種類() async {
        // Given
        let lookups = MockLookupManagementStoreFactory()
        var initial = MoreFeature.State(appVersion: "1.7.0")
        initial.path.append(
            .paymentMethodManagement(
                MoreFeature.PaymentMethodManagementElement.State(
                    handle: MockPaymentMethodManagementStoreFactory().makeHandle()
                )
            )
        )
        let store = Self.makeStore(initial: initial, lookupManagementStoreFactory: lookups)

        // When
        await store.send(.view(.entrySelected(.categories))) {
            let handle = try #require(lookups.handles.first)
            $0.path.removeAll()
            $0.path.append(
                .categoryManagement(MoreFeature.LookupManagementElement.State(handle: handle))
            )
        }

        // Then
        #expect(store.state.path.count == 1)
        #expect(lookups.kinds == [.category])
    }

    /// 驗證路徑推入設定頁時，目前入口推導為設定
    @Test
    func currentEntry_路徑推入設定頁_回傳設定() {
        // Given
        var state = MoreFeature.State(appVersion: "1.7.0")
        state.path.append(MockSettingsStoreFactory().makeElement())

        // When
        let entry = state.currentEntry

        // Then
        #expect(entry == .settings)
    }

    /// 驗證路徑推入付款方式主檔時，目前入口推導為付款方式入口
    @Test
    func currentEntry_路徑推入主檔頁_回傳對應入口() {
        // Given
        var state = MoreFeature.State(appVersion: "1.7.0")
        state.path.append(
            .paymentMethodManagement(
                MoreFeature.PaymentMethodManagementElement.State(
                    handle: MockPaymentMethodManagementStoreFactory().makeHandle()
                )
            )
        )

        // When
        let entry = state.currentEntry

        // Then
        #expect(entry == .paymentMethods)
    }

    /// 驗證商品類別與對帳狀態共用同一種元素時，目前入口仍分別推導為自己的入口
    @Test
    func currentEntry_路徑推入類別或對帳狀態頁_回傳各自的入口() {
        // Given
        let factory = MockLookupManagementStoreFactory()
        var categories = MoreFeature.State(appVersion: "1.7.0")
        categories.path.append(
            .categoryManagement(
                MoreFeature.LookupManagementElement.State(handle: factory.makeHandle(.category))
            )
        )
        var reconciliationStatuses = MoreFeature.State(appVersion: "1.7.0")
        reconciliationStatuses.path.append(
            .reconciliationStatusManagement(
                MoreFeature.LookupManagementElement.State(
                    handle: factory.makeHandle(.reconciliationStatus)
                )
            )
        )

        // When
        let entries = [categories.currentEntry, reconciliationStatuses.currentEntry]

        // Then
        #expect(entries == [.categories, .reconciliationStatuses])
    }

    /// 驗證路徑推入訂單來源主檔時，目前入口推導為訂單來源入口
    @Test
    func currentEntry_路徑推入訂單來源頁_回傳訂單來源入口() {
        // Given
        var state = MoreFeature.State(appVersion: "1.7.0")
        state.path.append(
            .orderSourceManagement(
                MoreFeature.OrderSourceManagementElement.State(
                    handle: MockOrderSourceManagementStoreFactory().makeHandle()
                )
            )
        )

        // When
        let entry = state.currentEntry

        // Then
        #expect(entry == .orderSources)
    }

    /// 驗證路徑推入費用項目主檔時，目前入口推導為費用項目入口
    @Test
    func currentEntry_路徑推入費用項目頁_回傳費用項目入口() {
        // Given
        var state = MoreFeature.State(appVersion: "1.7.0")
        state.path.append(
            .feeItemManagement(
                MoreFeature.FeeItemManagementElement.State(
                    handle: MockFeeItemManagementStoreFactory().makeHandle()
                )
            )
        )

        // When
        let entry = state.currentEntry

        // Then
        #expect(entry == .feeItems)
    }

    /// 驗證初始更多頁沒有目前工具，入口清單不會自動開啟任何工具
    @Test
    func currentEntry_未選取_路徑為空且無目前入口() {
        // Given
        let state = MoreFeature.State(appVersion: "1.7.0")

        // When
        let entry = state.currentEntry

        // Then
        #expect(state.path.isEmpty)
        #expect(entry == nil)
    }
}

// MARK: - Private Method

private extension MoreFeatureEntrySelectionTests {

    /// 建立隔離主檔目錄的更多頁 `TestStore`
    ///
    /// - Parameters:
    ///   - initial: 要驗證的初始狀態
    ///   - fxStoreFactory: 建立匯率頁 Store 的替身；沒有傳入時取用工廠會讓測試失敗
    ///   - quoteStoreFactory: 建立報價頁 Store 的替身；沒有傳入時取用工廠會讓測試失敗
    ///   - lookupManagementStoreFactory: 建立主檔管理頁 Store 的替身；沒有傳入時取用工廠會讓測試失敗
    /// - Returns: 不會污染其他測試主檔的 store
    static func makeStore(
        initial: MoreFeature.State = MoreFeature.State(appVersion: "1.7.0"),
        fxStoreFactory: MockFxStoreFactory? = nil,
        quoteStoreFactory: MockQuoteStoreFactory? = nil,
        lookupManagementStoreFactory: MockLookupManagementStoreFactory? = nil
    ) -> TestStoreOf<MoreFeature> {
        TestStore(initialState: initial) {
            MoreFeature()
        } withDependencies: {
            $0.defaultInMemoryStorage = InMemoryStorage()
            if let fxStoreFactory {
                $0.fxStoreFactory = fxStoreFactory.factory
            }
            if let quoteStoreFactory {
                $0.quoteStoreFactory = quoteStoreFactory.factory
            }
            if let lookupManagementStoreFactory {
                $0.lookupManagementStoreFactory = lookupManagementStoreFactory.factory
            }
        }
    }
}
