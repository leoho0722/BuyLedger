//
//  MoreFeatureRelaysTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/10/3.
//

import ComposableArchitecture
import Foundation
import Testing

@testable import BuyLedger

/// `MoreFeature` 的單元測試，以 `TestStore` 驗證更多頁如何把子頁面的要求與結果轉給 Root
@MainActor
@Suite(
    .dependencies(TestEnvironment.fixDateEnvironment),
    .dependencies(LedgerChangeClient.keepUnchanged)
)
struct MoreFeatureRelaysTests {

    // spectra-scenario: app-layer-boundaries / Selecting a customer from the customers screen
    /// 驗證客戶頁送出前往客戶訂單的輸出時，保留來源路徑與子頁狀態，再把目的地送給 Root
    ///
    /// - Throws: 找不到來源路徑識別碼時由 `#require` 丟出
    @Test
    func path_客戶頁前往客戶訂單_保留來源路徑並轉送委派() async throws {
        // Given
        var initial = MoreFeature.State(appVersion: "1.7.0")
        let fxFactory = MockFxStoreFactory()
        let fxHandle = fxFactory.makeHandle()
        initial.path.append(.fx(MoreFeature.FxElement.State(handle: fxHandle)))
        let factory = MockCustomersStoreFactory()
        initial.path.append(
            .customers(MoreFeature.CustomersElement.State(handle: factory.makeHandle()))
        )
        let sourcePathIDs = initial.path.ids
        let customerPathID = try #require(sourcePathIDs.last)
        let fxPathID = try #require(sourcePathIDs.first)

        let store = TestStore(initialState: initial) {
            MoreFeature()
        }

        // When
        await store.send(
            .path(
                .element(
                    id: customerPathID,
                    action: .customers(
                        .delegate(.navigate(.ordersOfCustomer(customerName: "Alice")))
                    )
                )
            )
        )

        // Then
        await store.receive(
            \.delegate.navigationRequested,
            .ordersOfCustomer(customerName: "Alice")
        )
        await store.finish()
        #expect(store.state.path.ids == sourcePathIDs)
        #expect(store.state.path[id: fxPathID, case: \.fx]?.handle == fxHandle)
        #expect(factory.closeCounts == [0])
    }

    // spectra-scenario: app-layer-boundaries / The element is removed with a waiting output
    // spectra-scenario: shared-presentation-store / An output emitted right before the element is removed
    /// 驗證移除客戶頁元素時，還沒取走的輸出仍以更多頁的委派送到根功能一次，之後 Store 關閉
    @Test
    func path_客戶頁關閉前的輸出_送達父層() async {
        // Given
        let factory = MockCustomersStoreFactory()
        let element = MoreFeature.CustomersElement.State(handle: factory.makeHandle())
        let initial = RootFeatureTestSupport.makeIsolatedRootState {
            var state = RootFeature.State()
            state.selectedTab = .more
            state.more.path.append(.customers(element))
            return state
        }
        factory.pendingOutputs = [.navigate(.ordersOfCustomer(customerName: "Alice"))]
        let store = TestStore(initialState: initial) {
            RootFeature()
        }

        // When
        await store.send(.more(.view(.entrySelected(nil)))) {
            $0.more.path.removeAll()
        }

        // Then
        await store.receive(
            \.more.delegate.navigationRequested,
            .ordersOfCustomer(customerName: "Alice")
        ) {
            $0.selectedTab = .orders
            $0.orders.list.dateContext = OrderDateContext(
                now: TestEnvironment.fixedNow,
                calendar: TestEnvironment.fixedCalendar()
            )
            $0.orders.list.searchText = "Alice"
        }
        await store.finish()
        #expect(factory.closeCounts == [1])
    }

    /// 驗證主檔改名時，送給 Root 的事件附上來源頁的主檔種類，讓 Root 只改對應的訂單欄位
    @Test
    func path_主檔改名_帶種類轉送委派() async {
        // Given
        let initial = withDependencies {
            $0.defaultInMemoryStorage = InMemoryStorage()
        } operation: {
            var state = MoreFeature.State(appVersion: "1.7.0")
            state.path.append(.lookupManagement(LookupManagementFeature.State(kind: .category)))
            return state
        }
        let store = TestStore(initialState: initial) {
            MoreFeature()
        }
        let rename = LookupItemRename(oldName: "美妝", newName: "彩妝")

        // When
        await store.send(
            .path(.element(id: 0, action: .lookupManagement(.delegate(.itemRenamed(rename)))))
        )

        // Then
        await store.receive(\.delegate, .lookupItemRenamed(kind: .category, rename: rename))
        await store.finish()
        #expect(store.state.path[id: 0, case: \.lookupManagement]?.kind == .category)
    }

    /// 驗證訂單來源改名時，送給 Root 的事件附上訂單來源種類，讓 Root 只改訂單的來源欄位
    @Test
    func path_訂單來源改名_帶種類轉送委派() async {
        // Given
        let initial = withDependencies {
            $0.defaultInMemoryStorage = InMemoryStorage()
        } operation: {
            var state = MoreFeature.State(appVersion: "1.7.0")
            state.path.append(.orderSourceManagement(OrderSourceManagementFeature.State()))
            return state
        }
        let store = TestStore(initialState: initial) {
            MoreFeature()
        }
        let rename = LookupItemRename(oldName: "蝦皮", newName: "蝦皮購物")

        // When
        await store.send(
            .path(.element(id: 0, action: .orderSourceManagement(.delegate(.itemRenamed(rename)))))
        )

        // Then
        await store.receive(\.delegate, .lookupItemRenamed(kind: .orderSource, rename: rename))
        await store.finish()
        #expect(store.state.path[id: 0, case: \.orderSourceManagement] != nil)
    }

    /// 驗證付款方式更正完成後，原樣送出同一份 `plan`，不重算，也不呼叫訂單寫入
    @Test
    func path_付款方式更正完成_轉送委派() async {
        // Given
        let initial = withDependencies {
            $0.defaultInMemoryStorage = InMemoryStorage()
        } operation: {
            var state = MoreFeature.State(appVersion: "1.7.0")
            state.path.append(.paymentMethodManagement(PaymentMethodManagementFeature.State()))
            return state
        }
        let store = TestStore(initialState: initial) {
            MoreFeature()
        }
        let plan = PaymentMethodEditPlan(
            originalName: "匯款",
            newName: "orders.edit.label.bankTransfer",
            flags: .none,
            hasChangedFlags: true,
            affectedOrders: [
                LedgerOrder.fixture(id: "PM-1", paymentMethod: "orders.edit.label.bankTransfer"),
            ]
        )

        // When
        await store.send(
            .path(
                .element(
                    id: 0,
                    action: .paymentMethodManagement(.delegate(.paymentMethodEdited(plan)))
                )
            )
        )

        // Then
        await store.receive(\.delegate.paymentMethodEdited, plan)
        await store.finish()
        #expect(store.state.path.count == 1)
    }

    // spectra-scenario: app-settings / A settings write updates the root's preferences
    /// 驗證設定頁送出設定變更後，更多頁把完整偏好送給 Root，設定頁維持開啟
    @Test
    func path_設定變更_轉送偏好委派() async {
        // Given
        let factory = MockSettingsStoreFactory()
        var initial = MoreFeature.State(appVersion: "1.7.0")
        initial.path.append(factory.makeElement())
        var expected = SettingsSnapshot.default
        expected.language = .english
        let store = TestStore(initialState: initial) {
            MoreFeature()
        }

        // When
        await store.send(
            .path(.element(id: 0, action: .settings(.delegate(.preferencesChanged(expected)))))
        )

        // Then
        await store.receive(\.delegate.preferencesChanged, expected)
        await store.finish()
        #expect(store.state.currentEntry == .settings)
        #expect(factory.closeCounts == [0])
    }

    // spectra-scenario: app-layer-boundaries / The element is removed with a waiting output
    // spectra-scenario: shared-presentation-store / An output emitted right before the element is removed
    /// 驗證離開設定頁時，還沒取走的設定變更仍更新根功能的偏好與投影，補送的開啟要求不推入狀態頁，之後 Store 關閉
    @Test("離開設定頁時還沒取走的設定變更仍送達根功能")
    func path_設定頁關閉前的輸出_送達父層() async {
        // Given
        let factory = MockSettingsStoreFactory()
        let element = factory.makeElement()
        let initial = RootFeatureTestSupport.makeIsolatedRootState {
            var state = RootFeature.State()
            state.selectedTab = .more
            state.more.path.append(element)
            return state
        }
        var expected = SettingsSnapshot.default
        expected.defaultCurrency = .jpy
        factory.pendingOutputs = [.preferencesChanged(expected), .navigate(.migrationStatus)]
        let store = TestStore(initialState: initial) {
            RootFeature()
        }

        // When
        await store.send(.more(.view(.entrySelected(nil)))) {
            $0.more.path.removeAll()
        }

        // Then
        await store.receive(\.more.delegate.preferencesChanged, expected) {
            $0.preferences = expected
            $0.orders.defaultCurrency = .jpy
        }
        await store.receive(\.more.migrationStatusRequested)
        await store.finish()
        #expect(factory.closeCounts == [1])
    }

    /// 驗證 Root 要求主檔目錄載入時，更多頁把載入請求交給目錄功能，目錄已載入時仍回報完成
    @Test
    func catalogLoadRequested_目錄已載入_轉送載入與完成通知() async {
        // Given
        var initial = withDependencies {
            $0.defaultInMemoryStorage = InMemoryStorage()
        } operation: {
            MoreFeature.State(appVersion: "1.7.0")
        }
        initial.catalog.hasLoaded = true
        let store = TestStore(initialState: initial) {
            MoreFeature()
        }

        // When
        await store.send(.catalogLoadRequested)

        // Then
        await store.receive(\.catalog.loadRequested)
        await store.receive(\.catalog.delegate, .loadFinished)
        await store.receive(\.delegate.catalogLoadFinished)
        await store.finish()
    }

    /// 驗證目錄功能完成載入後，更多頁通知 Root 完成，不直接要求訂單載入
    @Test
    func catalog_目錄載入完成_轉送完成委派() async {
        // Given
        let initial = withDependencies {
            $0.defaultInMemoryStorage = InMemoryStorage()
        } operation: {
            MoreFeature.State(appVersion: "1.7.0")
        }
        let store = TestStore(initialState: initial) {
            MoreFeature()
        }

        // When
        await store.send(.catalog(.delegate(.loadFinished)))

        // Then
        await store.receive(\.delegate.catalogLoadFinished)
        await store.finish()
    }

    /// 驗證 Root 要求新增選項時，更多頁把請求交給主檔目錄寫入，成功後更新目錄，並原樣把請求與結果送回 Root
    @Test
    func optionAdditionRequested_寫入成功_轉送請求與原表單的結果() async {
        // Given
        let initial = withDependencies {
            $0.defaultInMemoryStorage = InMemoryStorage()
        } operation: {
            MoreFeature.State(appVersion: "1.7.0")
        }
        let release = AsyncStream<Void>.makeStream()
        let request = LookupAdditionRequest(
            id: UUID(3),
            kind: .category,
            name: "香氛",
            flags: .none
        )
        let store = TestStore(initialState: initial) {
            MoreFeature()
        } withDependencies: {
            $0.lookupService.addItem = { _, _ in
                var iterator = release.stream.makeAsyncIterator()
                _ = await iterator.next()
                return LookupCatalog(categories: ["香氛"])
            }
        }

        // When
        await store.send(.optionAdditionRequested(request))

        // Then
        await store.receive(\.catalog.additionRequested, request)
        release.continuation.finish()
        await store.receive(\.catalog.additionResponse) {
            $0.catalog.$catalog.withLock {
                $0.categories = ["香氛"]
            }
        }
        await store.receive(\.catalog.delegate, .additionCompleted(request, isStored: true))
        await store.receive(\.delegate, .optionAdditionCompleted(request: request, isStored: true))
        await store.finish()
    }

    /// 驗證主檔目錄回報新增完成時，成功與失敗的結果都原樣轉送，保留原表單的識別值與儲存旗標
    ///
    /// - Parameter isStored: 主檔端回報的儲存結果
    @Test(arguments: [false, true])
    func catalog_新增選項已完成_原樣轉送結果(isStored: Bool) async {
        // Given
        let initial = withDependencies {
            $0.defaultInMemoryStorage = InMemoryStorage()
        } operation: {
            MoreFeature.State(appVersion: "1.7.0")
        }
        let request = LookupAdditionRequest(
            id: UUID(3),
            kind: .category,
            name: "香氛",
            flags: .none
        )
        let store = TestStore(initialState: initial) {
            MoreFeature()
        }

        // When
        await store.send(.catalog(.delegate(.additionCompleted(request, isStored: isStored))))

        // Then
        await store.receive(
            \.delegate,
            .optionAdditionCompleted(request: request, isStored: isStored)
        )
        await store.finish()
    }
}
