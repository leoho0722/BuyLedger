//
//  RootFeatureToolLoadCancellationTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/11/11.
//

import ComposableArchitecture
import Testing

@testable import BuyLedger

/// `RootFeature` 設定深連結的取消語意測試，交給更多頁移除工具後不再接收該工具的主檔回應
///
/// - Note: 堆疊變更透過 `MoreFeature` 的請求 action 處理，讓已移除工具的讀取隨之取消；
///   以沒有使用共用 Store 的訂單來源管理頁驗證
@MainActor
@Suite(
    .dependencies(TestEnvironment.fixDateEnvironment),
    .dependencies(LedgerChangeClient.keepUnchanged)
)
struct RootFeatureToolLoadCancellationTests {

    /// 驗證訂單來源頁讀取中從訂單要求 AI 設定時，切到更多頁並替換工具，已移除的頁面不再收到回應
    @Test
    func orders_訂單來源頁讀取中要求人工智慧設定_取消已移除工具的讀取() async {
        // Given
        let settingsStoreFactory = MockSettingsStoreFactory()
        var initial = RootFeatureTestSupport.makeIsolatedRootState(lookupKind: .orderSource)
        initial.selectedTab = .orders
        let releaseCatalog = AsyncStream<Void>.makeStream()
        let catalogStarted = AsyncStream<Void>.makeStream()
        let catalogFinished = AsyncStream<Void>.makeStream()
        let hasReadBeenCancelled = LockIsolated(false)
        let store = TestStore(initialState: initial) {
            RootFeature()
        } withDependencies: {
            $0.settingsStoreFactory = settingsStoreFactory.factory
            $0.lookupService.fetchCatalog = {
                catalogStarted.continuation.yield(())
                var iterator = releaseCatalog.stream.makeAsyncIterator()
                _ = await iterator.next()
                hasReadBeenCancelled.withValue {
                    $0 = Task.isCancelled
                }
                catalogFinished.continuation.finish()
                // 未取消時仍送出失敗回應，讓窮舉檢查能抓到已移除元素的遲到結果
                return LookupCatalogReadResult(
                    catalog: LookupCatalog(),
                    failedKinds: [.orderSource]
                )
            }
        }
        await store.send(
            .more(.path(.element(id: 0, action: .orderSourceManagement(.view(.task)))))
        )
        var startedIterator = catalogStarted.stream.makeAsyncIterator()
        _ = await startedIterator.next()

        // When
        await store.send(.orders(.delegate(.aiSettingsRequested))) {
            $0.selectedTab = .more
        }

        // Then
        await store.receive(\.more.settingsRequested) {
            let handle = try #require(settingsStoreFactory.handles.last)
            $0.more.path.removeAll()
            $0.more.path[id: 1] = .settings(MoreFeature.SettingsElement.State(handle: handle))
        }
        releaseCatalog.continuation.finish()
        var finishedIterator = catalogFinished.stream.makeAsyncIterator()
        _ = await finishedIterator.next()
        await store.finish()
        #expect(store.state.selectedTab == .more)
        #expect(store.state.more.path.count == 1)
        #expect(store.state.more.path[id: 0] == nil)
        #expect(store.state.more.path[id: 1, case: \.settings] != nil)
        #expect(hasReadBeenCancelled.value)
    }
}
