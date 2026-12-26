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

/// `MoreFeature` 的單元測試，以 TestStore 驗證更多頁推入各目的地時建立的狀態與建構資料，以及客戶頁共用 Store 的壽命
@MainActor
@Suite(.dependencies(LedgerChangeClient.keepUnchanged))
struct MoreFeatureTests {

    /// 驗證匯率頁返回後再進入時建立新狀態，來源幣別與金額回到預設值，且不保留載入中的旗標
    @Test
    func entrySelected_返回後再進入匯率頁_重設輸入與載入狀態() async {
        // Given
        var initial = MoreFeature.State(appVersion: "1.7.0")
        var previous = FxFeature.State()
        previous.fromCurrency = .usd
        previous.amount = 12_000
        previous.isLoading = true
        initial.path.append(.fx(previous))
        let store = makeStore(initial: initial)
        await store.send(.path(.popFrom(id: 0))) {
            $0.path.removeAll()
        }

        // When
        await store.send(.view(.entrySelected(.fx))) {
            $0.path.append(.fx(FxFeature.State()))
        }

        // Then
        #expect(store.state.path.count == 1)
        #expect(store.state.path[id: 1, case: \.fx]?.fromCurrency == .krw)
        #expect(store.state.path[id: 1, case: \.fx]?.amount == 150_000)
        #expect(store.state.path[id: 1, case: \.fx]?.snapshot == nil)
        #expect(store.state.path[id: 1, case: \.fx]?.isLoading == false)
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
        let initial = RootFeatureTestSupport.makeIsolatedRootState {
            var state = RootFeature.State()
            state.selectedTab = .more
            return state
        }
        let store = TestStore(initialState: initial) {
            RootFeature()
        } withDependencies: {
            $0.customersStoreFactory = factory.factory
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
            $0.more.path.removeAll()
            $0.more.path.append(.fx(FxFeature.State()))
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

    /// 驗證報價頁返回後再進入時，商品價格、運費與目標毛利都回到零，訂單來源與付款方式清空，匯率來源回到韓圓並重新建立
    @Test
    func entrySelected_返回後再進入報價頁_重設試算輸入與匯率來源() async {
        // Given
        var initial = MoreFeature.State(appVersion: "1.7.0")
        var previous = QuoteFeature.State()
        previous.itemPrice = 9_000
        previous.foreignDomesticShipping = 300
        previous.domesticShippingTWD = 60
        previous.internationalShippingTWD = 100
        previous.orderSource = "蝦皮"
        previous.paymentMethod = "信用卡"
        previous.targetMarginPercent = 20
        previous.rateSource.fromCurrency = .usd
        initial.path.append(.quote(previous))
        let store = makeStore(initial: initial)
        await store.send(.path(.popFrom(id: 0))) {
            $0.path.removeAll()
        }

        // When
        await store.send(.view(.entrySelected(.quote))) {
            $0.path.append(.quote(QuoteFeature.State()))
        }

        // Then
        let quote = store.state.path[id: 1, case: \.quote]
        #expect(quote?.itemPrice == 0)
        #expect(quote?.foreignDomesticShipping == 0)
        #expect(quote?.domesticShippingTWD == 0)
        #expect(quote?.internationalShippingTWD == 0)
        #expect(quote?.orderSource == "")
        #expect(quote?.paymentMethod == "")
        #expect(quote?.targetMarginPercent == 0)
        #expect(quote?.rateSource.fromCurrency == .krw)
        #expect(quote?.rateSource.snapshot == nil)
        await store.finish()
    }

    /// 驗證點選設定列時，先清空既有路徑，再以偏好、版本與辨識類型建立唯一的設定頁
    @Test
    func entrySelected_推入設定頁_帶入偏好版本與辨識類型() async {
        // Given
        let preferences = SettingsSnapshot(
            language: .english,
            defaultCurrency: .usd,
            monthlyProfitGoalTWD: 120_000,
            isAISummaryEnabled: true,
            aiSummaryProvider: .anthropic,
            aiSummaryModel: "claude-sonnet-5-5",
            isBiometricUnlockEnabled: true
        )
        var initial = MoreFeature.State(appVersion: "1.7.0 (312)")
        initial.preferences = preferences
        initial.biometryType = .faceID
        initial.path.append(.fx(FxFeature.State()))
        let store = makeStore(initial: initial)

        // When
        await store.send(.view(.entrySelected(.settings))) {
            $0.path.removeAll()
            $0.path.append(
                .settings(
                    SettingsFeature.State(
                        snapshot: preferences,
                        appVersion: "1.7.0 (312)",
                        biometryType: .faceID
                    )
                )
            )
        }

        // Then
        #expect(store.state.path.count == 1)
        #expect(store.state.path[id: 1, case: \.settings]?.language == .english)
        #expect(store.state.path[id: 1, case: \.settings]?.defaultCurrency == .usd)
        #expect(store.state.path[id: 1, case: \.settings]?.monthlyProfitGoalTWD == 120_000)
        #expect(store.state.path[id: 1, case: \.settings]?.snapshot == preferences)
        #expect(store.state.path[id: 1, case: \.settings]?.appVersion == "1.7.0 (312)")
        #expect(store.state.path[id: 1, case: \.settings]?.biometryType == .faceID)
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
    /// - Returns: 不會污染其他測試主檔的 store
    func makeStore(
        initial: MoreFeature.State = MoreFeature.State(appVersion: "1.7.0"),
        customersStoreFactory: MockCustomersStoreFactory? = nil
    ) -> TestStoreOf<MoreFeature> {
        TestStore(initialState: initial) {
            MoreFeature()
        } withDependencies: {
            $0.defaultInMemoryStorage = InMemoryStorage()
            if let customersStoreFactory {
                $0.customersStoreFactory = customersStoreFactory.factory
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
