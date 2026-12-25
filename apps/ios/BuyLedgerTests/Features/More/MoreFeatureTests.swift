//
//  MoreFeatureTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/10/3.
//

import ComposableArchitecture
import Foundation
import Testing

@testable import BuyLedger

/// `MoreFeature` 的單元測試，以 TestStore 驗證更多頁推入各目的地時建立的狀態與建構資料，以及工具頁共用 Store 的壽命
@MainActor
@Suite(.dependencies(LedgerChangeClient.keepUnchanged))
struct MoreFeatureTests {

    /// 驗證匯率頁返回後再進入時建立新的共用 Store，不沿用上一次的輸入與載入狀態
    @Test
    func entrySelected_返回後再進入匯率頁_建立新的Store() async {
        // Given
        let factory = MockFxStoreFactory()
        var initial = MoreFeature.State(appVersion: "1.7.0")
        initial.path.append(.fx(MoreFeature.FxElement.State(handle: factory.makeHandle())))
        let store = makeStore(initial: initial, fxStoreFactory: factory)
        await store.send(.path(.popFrom(id: 0))) {
            $0.path.removeAll()
        }

        // When
        await store.send(.view(.entrySelected(.fx))) {
            let handle = try #require(factory.handles.last)
            $0.path.append(.fx(MoreFeature.FxElement.State(handle: handle)))
        }

        // Then
        #expect(store.state.path.count == 1)
        #expect(factory.handles.count == 2)
        await store.finish()
    }

    /// 驗證推入客戶頁時以工廠建立一個共用 Store，元素持有它的 handle
    @Test
    func entrySelected_推入客戶頁_工廠建立Store一次() async {
        // Given
        let factory = MockCustomersStoreFactory()
        let store = makeStore(customersStoreFactory: factory)

        // When
        await store.send(.view(.entrySelected(.customers))) {
            let handle = try #require(factory.handles.first)
            $0.path.append(.customers(MoreFeature.CustomersElement.State(handle: handle)))
        }

        // Then
        #expect(factory.handles.count == 1)
        await store.finish()
    }

    // spectra-scenario: shared-presentation-store / Switching tabs and back
    // spectra-scenario: shared-presentation-store / Selecting the tool that is already open
    // spectra-scenario: shared-presentation-store / Popping the customers screen
    /// 驗證客戶頁在切換分頁與重選時沿用同一個 Store，換工具與返回清單時各關閉一次
    ///
    /// - Note: Store 由根功能最外層的比對關閉，所以經根功能送出更多頁的操作
    @Test
    func toolSelected_換工具與返回_客戶頁Store各關閉一次() async {
        // Given
        let factory = MockCustomersStoreFactory()
        let fxFactory = MockFxStoreFactory()
        let initial = RootFeatureTestSupport.makeIsolatedRootState {
            var state = RootFeature.State()
            state.selectedTab = .more
            return state
        }
        let store = TestStore(initialState: initial) {
            RootFeature()
        } withDependencies: {
            $0.customersStoreFactory = factory.factory
            $0.fxStoreFactory = fxFactory.factory
        }
        await store.send(.more(.view(.entrySelected(.customers)))) {
            let handle = try #require(factory.handles.first)
            $0.more.path.append(.customers(MoreFeature.CustomersElement.State(handle: handle)))
        }
        await store.send(.view(.tabSelected(.orders))) {
            $0.selectedTab = .orders
        }
        await store.send(.view(.tabSelected(.more))) {
            $0.selectedTab = .more
        }
        await store.send(.more(.view(.entrySelected(.customers))))
        let closeCountsBeforeLeaving = factory.closeCounts

        // When
        await store.send(.more(.view(.entrySelected(.fx)))) {
            let handle = try #require(fxFactory.handles.first)
            $0.more.path.removeAll()
            $0.more.path.append(.fx(MoreFeature.FxElement.State(handle: handle)))
        }
        await store.send(.more(.view(.entrySelected(.customers)))) {
            let handle = try #require(factory.handles.last)
            $0.more.path.removeAll()
            $0.more.path.append(.customers(MoreFeature.CustomersElement.State(handle: handle)))
        }
        await store.send(.more(.view(.entrySelected(nil)))) {
            $0.more.path.removeAll()
        }

        // Then
        await store.finish()
        #expect(closeCountsBeforeLeaving == [0])
        #expect(factory.handles.count == 2)
        #expect(factory.closeCounts == [1, 1])
        #expect(fxFactory.closeCounts == [1])
    }

    /// 驗證匯率頁與報價頁在切換分頁與重選時沿用同一個 Store，換工具與返回清單時各關閉一次，而且沒有其他事件
    ///
    /// - Note: Store 由根功能最外層的比對關閉，所以經根功能送出更多頁的操作
    @Test
    func toolSelected_匯率改選報價再返回_兩個Store各關閉一次() async {
        // Given
        let fxFactory = MockFxStoreFactory()
        let quoteFactory = MockQuoteStoreFactory()
        let initial = RootFeatureTestSupport.makeIsolatedRootState {
            var state = RootFeature.State()
            state.selectedTab = .more
            return state
        }
        let store = TestStore(initialState: initial) {
            RootFeature()
        } withDependencies: {
            $0.fxStoreFactory = fxFactory.factory
            $0.quoteStoreFactory = quoteFactory.factory
        }
        await store.send(.more(.view(.entrySelected(.fx)))) {
            let handle = try #require(fxFactory.handles.first)
            $0.more.path.append(.fx(MoreFeature.FxElement.State(handle: handle)))
        }
        await store.send(.view(.tabSelected(.orders))) {
            $0.selectedTab = .orders
        }
        await store.send(.view(.tabSelected(.more))) {
            $0.selectedTab = .more
        }
        await store.send(.more(.view(.entrySelected(.fx))))
        let closeCountsBeforeSwitching = fxFactory.closeCounts

        // When
        await store.send(.more(.view(.entrySelected(.quote)))) {
            let handle = try #require(quoteFactory.handles.first)
            $0.more.path.removeAll()
            $0.more.path.append(.quote(MoreFeature.QuoteElement.State(handle: handle)))
        }
        await store.send(.more(.view(.entrySelected(.quote))))
        let closeCountsBeforeLeaving = quoteFactory.closeCounts
        await store.send(.more(.view(.entrySelected(nil)))) {
            $0.more.path.removeAll()
        }

        // Then
        await store.finish()
        #expect(closeCountsBeforeSwitching == [0])
        #expect(closeCountsBeforeLeaving == [0])
        #expect(fxFactory.closeCounts == [1])
        #expect(quoteFactory.closeCounts == [1])
    }

    /// 驗證點選訂單來源列時，推入的主檔頁種類為訂單來源，且路徑只有這一頁
    @Test
    func entrySelected_推入訂單來源頁_建立對應種類() async {
        // Given
        let store = makeStore()

        // When
        await selectLookup(kind: .orderSource, store: store)

        // Then
        #expect(store.state.path[id: 0, case: \.orderSourceManagement] != nil)
        await store.finish()
    }

    /// 驗證點選商品類別列時，推入的主檔頁種類為商品類別，且路徑只有這一頁
    @Test
    func entrySelected_推入商品類別頁_建立對應種類() async {
        // Given
        let store = makeStore()

        // When
        await selectLookup(kind: .category, store: store)

        // Then
        #expect(store.state.path[id: 0, case: \.lookupManagement]?.kind == .category)
        await store.finish()
    }

    /// 驗證點選付款方式列時，推入的主檔頁種類為付款方式，且路徑只有這一頁
    @Test
    func entrySelected_推入付款方式頁_建立對應種類() async {
        // Given
        let store = makeStore()

        // When
        await selectLookup(kind: .paymentMethod, store: store)

        // Then
        #expect(store.state.path[id: 0, case: \.paymentMethodManagement] != nil)
        await store.finish()
    }

    /// 驗證點選對帳狀態列時，推入的主檔頁種類為對帳狀態，且路徑只有這一頁
    @Test
    func entrySelected_推入對帳狀態頁_建立對應種類() async {
        // Given
        let store = makeStore()

        // When
        await selectLookup(kind: .reconciliationStatus, store: store)

        // Then
        #expect(store.state.path[id: 0, case: \.lookupManagement]?.kind == .reconciliationStatus)
        await store.finish()
    }

    /// 驗證報價頁返回後再進入時建立新的共用 Store，不沿用上一次的試算輸入與匯率
    @Test
    func entrySelected_返回後再進入報價頁_建立新的Store() async {
        // Given
        let factory = MockQuoteStoreFactory()
        var initial = MoreFeature.State(appVersion: "1.7.0")
        initial.path.append(.quote(MoreFeature.QuoteElement.State(handle: factory.makeHandle())))
        let store = makeStore(initial: initial, quoteStoreFactory: factory)
        await store.send(.path(.popFrom(id: 0))) {
            $0.path.removeAll()
        }

        // When
        await store.send(.view(.entrySelected(.quote))) {
            let handle = try #require(factory.handles.last)
            $0.path.append(.quote(MoreFeature.QuoteElement.State(handle: handle)))
        }

        // Then
        #expect(store.state.path.count == 1)
        #expect(factory.handles.count == 2)
        await store.finish()
    }

    /// 驗證點選設定列時，先清空既有路徑，再以 App 版本建立一次共用 Store，元素持有它的 handle
    @Test("推入設定頁時以 App 版本建立 Store 一次")
    func entrySelected_推入設定頁_以App版本建立Store一次() async {
        // Given
        let factory = MockSettingsStoreFactory()
        var initial = MoreFeature.State(appVersion: "1.7.0 (312)")
        let fxFactory = MockFxStoreFactory()
        initial.path.append(.fx(MoreFeature.FxElement.State(handle: fxFactory.makeHandle())))
        let store = makeStore(initial: initial, settingsStoreFactory: factory)

        // When
        await store.send(.view(.entrySelected(.settings))) {
            let handle = try #require(factory.handles.first)
            $0.path.removeAll()
            $0.path.append(.settings(MoreFeature.SettingsElement.State(handle: handle)))
        }

        // Then
        #expect(store.state.path.count == 1)
        #expect(factory.appVersions == ["1.7.0 (312)"])
        #expect(factory.closeCounts == [0])
        await store.finish()
    }
}

// MARK: - Private Method

private extension MoreFeatureTests {

    /// 建立隔離主檔目錄的更多頁 `TestStore`
    ///
    /// - Parameters:
    ///   - initial: 要驗證的初始狀態
    ///   - customersStoreFactory: 建立客戶頁 Store 的替身；沒有傳入時取用工廠會讓測試失敗
    ///   - fxStoreFactory: 建立匯率頁 Store 的替身；沒有傳入時取用工廠會讓測試失敗
    ///   - quoteStoreFactory: 建立報價頁 Store 的替身；沒有傳入時取用工廠會讓測試失敗
    ///   - settingsStoreFactory: 建立設定頁 Store 的替身；沒有傳入時取用工廠會讓測試失敗
    /// - Returns: 不會污染其他測試主檔的 store
    func makeStore(
        initial: MoreFeature.State = MoreFeature.State(appVersion: "1.7.0"),
        customersStoreFactory: MockCustomersStoreFactory? = nil,
        fxStoreFactory: MockFxStoreFactory? = nil,
        quoteStoreFactory: MockQuoteStoreFactory? = nil,
        settingsStoreFactory: MockSettingsStoreFactory? = nil
    ) -> TestStoreOf<MoreFeature> {
        TestStore(initialState: initial) {
            MoreFeature()
        } withDependencies: {
            $0.defaultInMemoryStorage = InMemoryStorage()
            if let customersStoreFactory {
                $0.customersStoreFactory = customersStoreFactory.factory
            }
            if let fxStoreFactory {
                $0.fxStoreFactory = fxStoreFactory.factory
            }
            if let quoteStoreFactory {
                $0.quoteStoreFactory = quoteStoreFactory.factory
            }
            if let settingsStoreFactory {
                $0.settingsStoreFactory = settingsStoreFactory.factory
            }
        }
    }

    /// 送出一個主檔入口並完整斷言推入的種類
    ///
    /// - Parameters:
    ///   - kind: 預期建立的主檔種類
    ///   - store: 此條獨立測試的 store
    func selectLookup(kind: LookupKind, store: TestStoreOf<MoreFeature>) async {
        let entry: MoreFeature.Entry
        switch kind {
        case .orderSource:
            entry = .orderSources

        case .category:
            entry = .categories

        case .paymentMethod:
            entry = .paymentMethods

        case .reconciliationStatus:
            entry = .reconciliationStatuses
        }
        await store.send(.view(.entrySelected(entry))) {
            $0.path.append(RootFeatureTestSupport.makeLookupElement(for: kind))
        }
    }
}
