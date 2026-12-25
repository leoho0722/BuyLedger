//
//  MoreFeatureToolLoadCancellationTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/11/11.
//

import ComposableArchitecture
import Testing

@testable import BuyLedger

/// `MoreFeature` 的單元測試，固定返回入口或切換工具時取消已移除元素讀取的語意
///
/// - Note: 以沒有使用共用 Store 的訂單來源管理頁驗證；共用 Store 的讀取由關閉 Store 停止。
///   測試固定 TCA 1.26.2 的行為，TCA 改變取消語意時會轉紅，
///   屆時重審 `.claude/rules/ios-navigation.md` 的 `.task` 規則
@MainActor
@Suite(
    .dependencies(TestEnvironment.fixDateEnvironment),
    .dependencies(LedgerChangeClient.keepUnchanged)
)
struct MoreFeatureToolLoadCancellationTests {

    /// 驗證訂單來源頁讀取中返回入口清單時，移除元素會取消讀取，放行替身後也沒有主檔回應
    @Test
    func entrySelected_訂單來源頁讀取中返回入口_取消讀取且不接收主檔回應() async {
        // Given
        let releaseCatalog = AsyncStream<Void>.makeStream()
        let catalogStarted = AsyncStream<Void>.makeStream()
        let catalogFinished = AsyncStream<Void>.makeStream()
        let hasReadBeenCancelled = LockIsolated(false)
        let store = TestStore(initialState: makeInitialState()) {
            MoreFeature()
        } withDependencies: {
            $0.lookupService.fetchCatalog = {
                catalogStarted.continuation.yield(())
                var iterator = releaseCatalog.stream.makeAsyncIterator()
                _ = await iterator.next()
                hasReadBeenCancelled.withValue {
                    $0 = Task.isCancelled
                }
                catalogFinished.continuation.finish()
                // 未取消時仍送出失敗回應，讓窮舉檢查能抓到遲到的結果
                return LookupCatalogReadResult(
                    catalog: LookupCatalog(),
                    failedKinds: [.orderSource]
                )
            }
        }
        await store.send(.path(.element(id: 0, action: .orderSourceManagement(.view(.task)))))
        var startedIterator = catalogStarted.stream.makeAsyncIterator()
        _ = await startedIterator.next()

        // When
        await store.send(.view(.entrySelected(nil))) {
            $0.path.removeAll()
        }

        // Then
        releaseCatalog.continuation.finish()
        var finishedIterator = catalogFinished.stream.makeAsyncIterator()
        _ = await finishedIterator.next()
        await store.finish()
        #expect(store.state.path.isEmpty)
        #expect(hasReadBeenCancelled.value)
    }

    /// 驗證訂單來源頁讀取中改選匯率頁時，取消已移除元素的讀取，放行後也沒有遲到的主檔回應
    @Test
    func entrySelected_訂單來源頁讀取中改選匯率_取消舊讀取且不接收主檔回應() async {
        // Given
        let releaseCatalog = AsyncStream<Void>.makeStream()
        let catalogStarted = AsyncStream<Void>.makeStream()
        let catalogFinished = AsyncStream<Void>.makeStream()
        let hasReadBeenCancelled = LockIsolated(false)
        let fxFactory = MockFxStoreFactory()
        let store = TestStore(initialState: makeInitialState()) {
            MoreFeature()
        } withDependencies: {
            $0.fxStoreFactory = fxFactory.factory
            $0.lookupService.fetchCatalog = {
                catalogStarted.continuation.yield(())
                var iterator = releaseCatalog.stream.makeAsyncIterator()
                _ = await iterator.next()
                hasReadBeenCancelled.withValue {
                    $0 = Task.isCancelled
                }
                catalogFinished.continuation.finish()
                // 未取消時仍送出失敗回應，讓窮舉檢查能抓到遲到的結果
                return LookupCatalogReadResult(
                    catalog: LookupCatalog(),
                    failedKinds: [.orderSource]
                )
            }
        }
        await store.send(.path(.element(id: 0, action: .orderSourceManagement(.view(.task)))))
        var startedIterator = catalogStarted.stream.makeAsyncIterator()
        _ = await startedIterator.next()

        // When
        await store.send(.view(.entrySelected(.fx))) {
            let handle = try #require(fxFactory.handles.first)
            $0.path.removeAll()
            $0.path.append(.fx(MoreFeature.FxElement.State(handle: handle)))
        }

        // Then
        releaseCatalog.continuation.finish()
        var finishedIterator = catalogFinished.stream.makeAsyncIterator()
        _ = await finishedIterator.next()
        await store.finish()
        #expect(store.state.path.count == 1)
        #expect(store.state.path[id: 0] == nil)
        #expect(store.state.path[id: 1, case: \.fx] != nil)
        #expect(hasReadBeenCancelled.value)
    }
}

// MARK: - Private Method

private extension MoreFeatureToolLoadCancellationTests {

    /// 在獨立記憶體儲存建立已開啟訂單來源頁的更多頁，避免影響其他測試的主檔目錄
    ///
    /// - Returns: 只有訂單來源頁且主檔目錄隔離的更多頁狀態，頁面尚未啟動讀取
    func makeInitialState() -> MoreFeature.State {
        withDependencies {
            $0.defaultInMemoryStorage = InMemoryStorage()
        } operation: {
            var state = MoreFeature.State(appVersion: "1.7.0")
            state.path.append(RootFeatureTestSupport.makeLookupElement(for: .orderSource))
            return state
        }
    }
}
