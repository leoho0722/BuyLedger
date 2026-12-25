//
//  RootFeatureAISummaryProjectionTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/10/9.
//

import ComposableArchitecture
import Testing

@testable import BuyLedger

/// `RootFeature` 的單元測試，以 TestStore 驗證 AI 摘要在偏好改動前後使用的供應商與模型，以及關閉時共用 Store 的收尾
@MainActor
@Suite(.dependencies(LedgerChangeClient.keepUnchanged))
struct RootFeatureAISummaryProjectionTests {

    /// 驗證建立根狀態時已帶入啟用的 AI 摘要偏好，第一次要求摘要即使用初始偏好的模型
    @Test
    func orders_初始偏好啟用摘要_第一個摘要使用初始模型() async {
        // Given
        let factory = MockAISummaryStoreFactory()
        let initial = RootFeatureTestSupport.makeIsolatedRootState {
            RootFeature.State(preferences: makePreferences(model: "initial-model"))
        }
        let store = TestStore(initialState: initial) {
            RootFeature()
        } withDependencies: {
            $0.aiSummaryStoreFactory = factory.factory
        }

        // When
        await store.send(.orders(.list(.delegate(.requested(.aiSummary))))) {
            let handle = try #require(factory.handles.first)
            $0.orders.presentation.destination = .aiSummary(
                OrdersPresentationFeature.AISummaryElement.State(handle: handle)
            )
        }

        // Then
        #expect(store.state.orders.aiSummarySettings.isEnabled)
        #expect(store.state.orders.aiSummarySettings.provider == .anthropic)
        #expect(store.state.orders.aiSummarySettings.model == "initial-model")
        #expect(factory.requests == [makeEmptyListRequest(model: "initial-model")])
    }

    /// 驗證偏好改成停用摘要並換新模型時，已開啟的摘要沿用原本的 Store，不重新產生也不關閉
    @Test
    func more_偏好改動時已開啟的摘要_保留原本的Store() async {
        // Given
        let factory = MockAISummaryStoreFactory()
        let preferences = makePreferences(model: "old-model")
        var initial = RootFeatureTestSupport.makeIsolatedRootState {
            RootFeature.State(preferences: preferences)
        }
        let opened = OrdersPresentationFeature.Destination.State.aiSummary(
            OrdersPresentationFeature.AISummaryElement.State(handle: factory.makeHandle())
        )
        initial.orders.presentation.destination = opened
        var disabled = preferences
        disabled.isAISummaryEnabled = false
        disabled.aiSummaryModel = "new-model"
        let store = TestStore(initialState: initial) {
            RootFeature()
        } withDependencies: {
            $0.aiSummaryStoreFactory = factory.factory
        }

        // When
        await store.send(.more(.delegate(.preferencesChanged(disabled)))) {
            $0.preferences = disabled
            $0.orders.aiSummarySettings = OrderAISummarySettings(
                isEnabled: false,
                provider: .anthropic,
                model: "new-model"
            )
        }

        // Then
        #expect(store.state.orders.aiSummarySettings.provider == .anthropic)
        #expect(store.state.orders.presentation.destination == opened)
        #expect(factory.requests == [])
        #expect(factory.closeCounts == [0])
    }

    /// 驗證偏好已改為新模型後要求摘要，新摘要使用新模型，不沿用舊模型
    @Test
    func orders_偏好改動後重新開啟摘要_使用新模型() async {
        // Given
        let factory = MockAISummaryStoreFactory()
        let preferences = makePreferences(model: "old-model")
        var initial = RootFeatureTestSupport.makeIsolatedRootState {
            RootFeature.State(preferences: preferences)
        }
        var enabled = preferences
        enabled.aiSummaryModel = "new-model"
        initial.preferences = enabled
        initial.orders.aiSummarySettings = OrderAISummarySettings(
            isEnabled: true,
            provider: .anthropic,
            model: "new-model"
        )
        let store = TestStore(initialState: initial) {
            RootFeature()
        } withDependencies: {
            $0.aiSummaryStoreFactory = factory.factory
        }

        // When
        await store.send(.orders(.list(.delegate(.requested(.aiSummary))))) {
            let handle = try #require(factory.handles.first)
            $0.orders.presentation.destination = .aiSummary(
                OrdersPresentationFeature.AISummaryElement.State(handle: handle)
            )
        }

        // Then
        #expect(store.state.orders.aiSummarySettings.isEnabled)
        #expect(store.state.orders.aiSummarySettings.model == "new-model")
        #expect(factory.requests == [makeEmptyListRequest(model: "new-model")])
    }

    /// 驗證點摘要的關閉後 sheet 收起，Store 只關閉一次
    @Test
    func orders_點摘要的關閉_收起sheet並關閉Store一次() async {
        // Given
        let factory = MockAISummaryStoreFactory()
        let store = TestStore(initialState: makeOpenedState(handle: factory.makeHandle())) {
            RootFeature()
        }

        // When
        await store.send(
            .orders(
                .presentation(.destination(.presented(.aiSummary(.delegate(.closeRequested)))))
            )
        )

        // Then
        await store.receive(\.orders.presentation.aiSummaryCloseRequested) {
            $0.orders.presentation.destination = nil
            $0.orders.presentation.queue.isFormClosing = true
        }
        await store.finish()
        #expect(factory.closeCounts == [1])
    }

    // spectra-scenario: app-layer-boundaries / The element is removed with a waiting output
    // spectra-scenario: shared-presentation-store / An output emitted right before the element is removed
    /// 驗證滑掉摘要時還沒取走的關閉要求，補送成和點關閉相同的事件，之後 Store 關閉一次
    @Test
    func orders_滑掉摘要時還有輸出_補送相同的事件並關閉Store() async {
        // Given
        let factory = MockAISummaryStoreFactory()
        let store = TestStore(initialState: makeOpenedState(handle: factory.makeHandle())) {
            RootFeature()
        }
        factory.pendingOutputs = [.closeRequested]

        // When
        await store.send(.orders(.presentation(.destination(.dismiss)))) {
            $0.orders.presentation.destination = nil
            $0.orders.presentation.queue.isFormClosing = true
        }

        // Then
        await store.receive(\.orders.presentation.aiSummaryCloseRequested)
        await store.finish()
        #expect(factory.closeCounts == [1])
    }
}

// MARK: - Private Method

private extension RootFeatureAISummaryProjectionTests {

    /// 建立已啟用 AI 摘要的偏好
    ///
    /// - Parameter model: 使用的模型名稱
    /// - Returns: 供應商為 Anthropic 的偏好
    func makePreferences(model: String) -> SettingsSnapshot {
        var preferences = SettingsSnapshot.default
        preferences.isAISummaryEnabled = true
        preferences.aiSummaryProvider = .anthropic
        preferences.aiSummaryModel = model
        return preferences
    }

    /// 建立已經開啟 AI 摘要的根狀態
    ///
    /// - Parameter handle: 摘要使用的 handle
    /// - Returns: 訂單分頁正在呈現摘要的根狀態
    func makeOpenedState(handle: AISummaryStoreFactory.Handle) -> RootFeature.State {
        var state = RootFeatureTestSupport.makeIsolatedRootState()
        state.orders.presentation.destination = .aiSummary(
            OrdersPresentationFeature.AISummaryElement.State(handle: handle)
        )
        return state
    }

    /// 建立清單沒有任何訂單時預期送出的摘要要求
    ///
    /// - Parameter model: 使用的模型名稱
    /// - Returns: 帶完整指令的摘要要求
    func makeEmptyListRequest(model: String) -> AISummaryStoreFactory.Request {
        AISummaryStoreFactory.Request(
            prompt: """
                你是個人代購 App 的分析助理。以下是目前訂單列表的商品明細(涵蓋目前列表所有類別)，每行格式為「- [類別] 商品名稱 x數量 @ 單價 幣別」：

                (目前列表沒有任何商品明細)

                請用正體中文、以 Markdown 格式總結這些商品明細，內容包含：
                - 一個 `##` 層級的標題
                - 各品項的品名以及購買的總數量 (如果品名有編號的話，請照編號排序；如果沒有編號的話，請照字母順序排序)

                請以條列與粗體強調重點，全文控制在約 200–300 字。只根據上面提供的資料作答，不要杜撰未出現的商品、數字或結論。
                """,
            provider: .anthropic,
            model: model
        )
    }
}
