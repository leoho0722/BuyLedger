//
//  RootFeatureTabSelectionTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/10/3.
//

import ComposableArchitecture
import Foundation
import Testing

@testable import BuyLedger

/// `RootFeature` 的單元測試，以 `TestStore` 驗證切換根分頁時更多頁導覽狀態的保留
@MainActor
@Suite(.dependencies(LedgerChangeClient.keepUnchanged))
struct RootFeatureTabSelectionTests {

    /// 驗證更多頁停在設定頁時切到訂單分頁，`tabSelected` 保留導覽路徑，設定頁的共用 Store 不關閉
    @Test
    func tabSelected_設定頁非空時切到訂單_保留更多路徑與設定頁Store() async {
        // Given
        let factory = MockSettingsStoreFactory()
        let element = factory.makeElement()
        var state = RootFeatureTestSupport.makeIsolatedRootState {
            var initial = RootFeature.State()
            initial.more.path.append(element)
            return initial
        }
        state.selectedTab = .more

        let store = TestStore(initialState: state) {
            RootFeature()
        }

        // When
        await store.send(.view(.tabSelected(.orders))) {
            $0.selectedTab = .orders
        }

        // Then
        await store.finish()
        #expect(store.state.more.path.count == 1)
        #expect(store.state.more.path[id: 0] == element)
        #expect(factory.closeCounts == [0])
    }

    /// 驗證更多頁停在主檔管理頁時切到訂單分頁，`tabSelected` 保留導覽路徑，管理頁的共用 Store 沒有關閉
    @Test
    func tabSelected_主檔頁非空時切到訂單_保留更多路徑與共用Store() async {
        // Given
        let factory = MockLookupManagementStoreFactory()
        let state = makeStateShowingCategories(from: factory)
        let store = TestStore(initialState: state) {
            RootFeature()
        }

        // When
        await store.send(.view(.tabSelected(.orders))) {
            $0.selectedTab = .orders
        }

        // Then
        #expect(store.state.more.path == state.more.path)
        #expect(store.state.more.currentEntry == .categories)
        #expect(factory.closeCounts == [0])
    }

    /// 驗證再次選取目前的更多分頁時，`tabSelected` 不改變任何狀態
    @Test
    func tabSelected_選取目前分頁_狀態不變() async {
        // Given
        let factory = MockLookupManagementStoreFactory()
        let store = TestStore(initialState: makeStateShowingCategories(from: factory)) {
            RootFeature()
        }

        // When
        await store.send(.view(.tabSelected(.more)))

        // Then
        #expect(store.state.more.path.count == 1)
        #expect(store.state.selectedTab == .more)
    }
}

// MARK: - Private Method

private extension RootFeatureTabSelectionTests {

    /// 建立停在更多分頁、開著商品類別管理頁的根狀態
    ///
    /// - Parameter factory: 建立管理頁共用 Store 的替身
    /// - Returns: 更多頁只有商品類別管理頁的根狀態
    func makeStateShowingCategories(
        from factory: MockLookupManagementStoreFactory
    ) -> RootFeature.State {
        RootFeatureTestSupport.makeIsolatedRootState {
            var state = RootFeature.State()
            state.selectedTab = .more
            state.more.path.append(
                .categoryManagement(
                    MoreFeature.LookupManagementElement.State(handle: factory.makeHandle(.category))
                )
            )
            return state
        }
    }
}
