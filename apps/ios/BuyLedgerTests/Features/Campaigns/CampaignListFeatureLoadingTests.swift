//
//  CampaignListFeatureLoadingTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/10/2.
//

import ComposableArchitecture
import Foundation
import Testing

@testable import BuyLedger

/// `CampaignListFeature` 的單元測試，以 TestStore 逐步驗證載入中的 `task` 與重試請求
@MainActor
@Suite(.dependencies(TestEnvironment.fixDateEnvironment))
struct CampaignListFeatureLoadingTests {

    /// 驗證載入中列表再次出現時仍交出載入請求，是否重讀由載入器判斷，列表不改它持有的旗標
    @Test
    func task_載入中再次出現_委派載入而不改唯讀旗標() async {
        // Given
        let initial = CampaignListFeatureTestSupport.makeState()
        initial.$isLoading = SharedReader(value: true)
        let store = TestStore(initialState: initial) {
            CampaignListFeature()
        }

        // When
        await store.send(.view(.task)) {
            $0.dateContext = CampaignDateContext(
                now: TestEnvironment.fixedNow,
                calendar: TestEnvironment.fixedCalendar()
            )
        }

        // Then
        await store.receive(\.delegate.loadRequested)
        await store.finish()
        #expect(store.state.isLoading)
        #expect(store.state.hasLoaded == false)
    }

    /// 驗證載入未完成時按重試，列表更新日期脈絡並照常交出載入請求，去重交給持有旗標的載入器
    @Test
    func retryTapped_載入中重試_委派載入而不改唯讀旗標() async {
        // Given
        let initial = CampaignListFeatureTestSupport.makeState()
        initial.$isLoading = SharedReader(value: true)
        let store = TestStore(initialState: initial) {
            CampaignListFeature()
        }

        // When
        await store.send(.view(.retryTapped)) {
            $0.dateContext = CampaignDateContext(
                now: TestEnvironment.fixedNow,
                calendar: TestEnvironment.fixedCalendar()
            )
        }

        // Then
        await store.receive(\.delegate.loadRequested)
        await store.finish()
        #expect(store.state.isLoading)
    }
}
