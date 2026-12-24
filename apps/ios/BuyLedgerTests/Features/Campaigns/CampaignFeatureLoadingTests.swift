//
//  CampaignFeatureLoadingTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/10/8.
//

import ComposableArchitecture
import Foundation
import Testing

@testable import BuyLedger

/// `CampaignFeature` 的單元測試，涵蓋首次讀取失敗後的重新讀取
@MainActor
@Suite(
    .dependencies(TestEnvironment.fixDateEnvironment),
    .dependencies(LedgerChangeClient.keepUnchanged)
)
struct CampaignFeatureLoadingTests {

    /// 驗證首次讀取失敗後，列表再次出現或點重試時重新讀取一次，並顯示讀到的開團
    ///
    /// - Parameter interaction: 列表要求載入的入口
    @Test(arguments: [CampaignListFeature.Action.View.task, .retryTapped])
    func list_首次讀取失敗後再請求_重讀並顯示開團(interaction: CampaignListFeature.Action.View) async {
        // Given
        let campaign = Campaign(
            id: "C1",
            name: "測試開團",
            openDate: Date(timeIntervalSince1970: 1_775_001_600),
            closeDate: nil,
            status: .ongoing,
            settledDate: nil,
            notes: ""
        )
        let responses = AsyncStream<Result<[Campaign], PersistenceError>>.makeStream()
        let calls = LockIsolated(0)
        let fetch: CampaignService.FetchCampaigns = { () throws(PersistenceError) in
            calls.withValue {
                $0 += 1
            }
            var iterator = responses.stream.makeAsyncIterator()
            guard let result = await iterator.next() else {
                throw .fetchFailed(
                    underlying: TestErrors.makeUnderlyingError(message: "stream ended")
                )
            }
            return try result.get()
        }
        let initial = CampaignFeature.State()
        initial.load.$errorMessage.withLock {
            $0 = "campaigns.list.message.campaignsLoadedTry"
        }
        let store = TestStore(initialState: initial) {
            CampaignFeature()
        } withDependencies: {
            $0.campaignService.fetchCampaigns = fetch
        }

        // When
        await store.send(.list(.view(interaction))) {
            $0.list.dateContext = CampaignDateContext(
                now: TestEnvironment.fixedNow,
                calendar: TestEnvironment.fixedCalendar()
            )
            $0.load.$isLoading.withLock {
                $0 = true
            }
            $0.load.$errorMessage.withLock {
                $0 = nil
            }
        }

        // Then
        await store.receive(\.list.delegate.loadRequested)
        await store.receive(\.load.loadRequested) {
            $0.load.refreshGate.beginRead(sequence: 0)
        }
        responses.continuation.yield(.success([campaign]))
        responses.continuation.finish()
        await store.receive(\.load.campaignsResponse) {
            $0.load.$isLoading.withLock {
                $0 = false
            }
            $0.load.$hasLoaded.withLock {
                $0 = true
            }
            $0.$campaigns.withLock {
                $0 = [campaign]
            }
        }
        await store.receive(\.load.delegate.contentApplied)
        await store.finish()
        #expect(calls.value == 1)
        #expect(store.state.list.campaigns == [campaign])
        #expect(store.state.list.loadState == .loaded)
        #expect(store.state.list.errorMessage == nil)
    }
}
