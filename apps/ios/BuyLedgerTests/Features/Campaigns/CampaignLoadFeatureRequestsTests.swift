//
//  CampaignLoadFeatureRequestsTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/10/8.
//

import ComposableArchitecture
import Foundation
import Testing

@testable import BuyLedger

/// `CampaignLoadFeature` 的單元測試，以 TestStore 逐步驗證重複請求的去重與失敗後的重新讀取
@MainActor
@Suite(
    .dependencies(TestEnvironment.fixDateEnvironment),
    .dependencies(LedgerChangeClient.keepUnchanged)
)
struct CampaignLoadFeatureRequestsTests {

    /// 驗證第一次讀取尚未完成時再次請求不重新讀取，讀取完成後只自動結單一次，寫完後重新讀取
    @Test
    func loadRequested_第一次讀取暫停時重複請求_只讀取與結單一次() async {
        // Given
        let overdue = Campaign.fixture(
            id: "past",
            name: "三月日本團",
            closeDate: Date(timeIntervalSince1970: 1_776_643_200),
            status: .ongoing
        )
        let closed = Campaign(
            id: "past",
            name: "三月日本團",
            openDate: Date(timeIntervalSince1970: 1_775_001_600),
            closeDate: Date(timeIntervalSince1970: 1_776_643_200),
            status: .closed,
            settledDate: nil,
            notes: ""
        )
        let reads = LockIsolated(0)
        let saved = LockIsolated<[Campaign]>([])
        let stored = LockIsolated([overdue])
        let started = AsyncStream<Void>.makeStream()
        let release = AsyncStream<Void>.makeStream()
        let store = TestStore(initialState: CampaignLoadFeatureTestSupport.makeState()) {
            CampaignLoadFeature()
        } withDependencies: {
            $0.campaignService.fetchCampaigns = {
                reads.withValue {
                    $0 += 1
                }
                started.continuation.yield(())
                var iterator = release.stream.makeAsyncIterator()
                _ = await iterator.next()
                return stored.value
            }
            $0.campaignService.saveCampaign = { campaign in
                saved.withValue {
                    $0.append(campaign)
                }
                stored.setValue([campaign])
            }
        }
        await store.send(.loadRequested) {
            $0.$isLoading.withLock {
                $0 = true
            }
            $0.refreshGate.beginRead(sequence: 0)
        }

        // When
        await store.send(.loadRequested)

        // Then
        var iterator = started.stream.makeAsyncIterator()
        _ = await iterator.next()
        #expect(reads.value == 1)
        #expect(store.state.isLoading)
        release.continuation.finish()
        started.continuation.finish()
        await store.receive(\.campaignsResponse) {
            $0.$isLoading.withLock {
                $0 = false
            }
            $0.$hasLoaded.withLock {
                $0 = true
            }
            $0.$campaigns.withLock {
                $0 = [closed]
            }
            $0.refreshGate.isHoldingRefreshes = true
        }
        await store.receive(\.delegate.contentApplied)
        await store.receive(\.autoCloseResponse) {
            $0.refreshGate.isHoldingRefreshes = false
        }
        await store.receive(\.campaignsResponse)
        await store.receive(\.delegate.contentApplied)
        await store.finish()
        // 結單寫完後重新讀取一次
        #expect(reads.value == 2)
        #expect(saved.value.count == 1)
        #expect(saved.value == [closed])
    }

    /// 驗證首次讀取失敗後再次請求，會先清除錯誤訊息，再重新讀取成功
    @Test
    func loadRequested_首次讀取失敗後再次請求_重新讀取成功() async {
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
        let calls = LockIsolated(0)
        let fetch: CampaignService.FetchCampaigns = {
            calls.withValue {
                $0 += 1
            }
            return [campaign]
        }
        let initial = CampaignLoadFeatureTestSupport.makeState()
        initial.$isLoading.withLock {
            $0 = false
        }
        initial.$hasLoaded.withLock {
            $0 = false
        }
        initial.$errorMessage.withLock {
            $0 = "campaigns.list.message.campaignsLoadedTry"
        }
        let store = TestStore(initialState: initial) {
            CampaignLoadFeature()
        } withDependencies: {
            $0.campaignService.fetchCampaigns = fetch
        }

        // When
        await store.send(.loadRequested) {
            $0.$isLoading.withLock {
                $0 = true
            }
            $0.$errorMessage.withLock {
                $0 = nil
            }
            $0.refreshGate.beginRead(sequence: 0)
        }

        // Then
        await store.receive(\.campaignsResponse) {
            $0.$isLoading.withLock {
                $0 = false
            }
            $0.$hasLoaded.withLock {
                $0 = true
            }
            $0.$campaigns.withLock {
                $0 = [campaign]
            }
        }
        await store.receive(\.delegate.contentApplied)
        await store.finish()
        #expect(calls.value == 1)
        #expect(store.state.errorMessage == nil)
    }

    // spectra-scenario: shared-presentation-store / A change during the first load
    /// 驗證第一次讀取途中收到變更時，先顯示這次結果或失敗，再重新讀取一次並清除錯誤
    ///
    /// - Parameter isFirstReadFailing: 第一次讀取是否失敗
    @Test("第一次讀取開團途中收到變更時，讀完後再讀一次", .timeLimit(.minutes(1)), arguments: [false, true])
    func refreshRequested_第一次讀取途中收到變更_讀完後再讀一次(isFirstReadFailing: Bool) async {
        // Given
        let campaign = Campaign.fixture(id: "C1", name: "四月團")
        let reads = LockIsolated(0)
        let firstRelease = Signal()
        let secondRelease = Signal()
        let changes = FakeLedgerChanges()
        let fetch: CampaignService.FetchCampaigns = { () throws(PersistenceError) in
            let read = reads.withValue {
                $0 += 1
                return $0
            }
            guard read == 1 else {
                await secondRelease.wait()
                return [campaign]
            }
            await firstRelease.wait()
            guard !isFirstReadFailing else {
                throw .fetchFailed(underlying: TestErrors.makeUnderlyingError(message: "read"))
            }
            return []
        }
        let store = TestStore(initialState: CampaignLoadFeatureTestSupport.makeState()) {
            CampaignLoadFeature()
        } withDependencies: {
            $0.ledgerChangeClient = changes.client
            $0.campaignService.fetchCampaigns = fetch
        }
        await store.send(.loadRequested) {
            $0.$isLoading.withLock {
                $0 = true
            }
            $0.refreshGate.beginRead(sequence: 0)
        }

        // When
        changes.advance()
        await store.send(.refreshRequested(sequence: 1)) {
            _ = $0.refreshGate.requestRefresh(
                sequence: 1,
                currentSequence: 1,
                hasLoaded: false,
                isLoading: true
            )
        }
        firstRelease.send()

        // Then
        await store.receive(\.campaignsResponse) {
            $0.$isLoading.withLock {
                $0 = false
            }
            if isFirstReadFailing {
                $0.$errorMessage.withLock {
                    $0 = "campaigns.list.message.campaignsLoadedTry"
                }
            } else {
                $0.$hasLoaded.withLock {
                    $0 = true
                }
            }
            $0.refreshGate.beginRead(sequence: 1)
        }
        if isFirstReadFailing {
            await store.receive(\.delegate.loadFailed)
        } else {
            await store.receive(\.delegate.contentApplied)
        }
        secondRelease.send()
        await store.receive(\.campaignsResponse) {
            $0.$hasLoaded.withLock {
                $0 = true
            }
            $0.$errorMessage.withLock {
                $0 = nil
            }
            $0.$campaigns.withLock {
                $0 = [campaign]
            }
        }
        await store.receive(\.delegate.contentApplied)
        await store.finish()
        #expect(reads.value == 2)
    }

    // spectra-scenario: shared-presentation-store / A change before anything was loaded
    /// 驗證從未載入時收到變更不讀取，之後的第一次載入包含這筆變更
    @Test("還沒載入過時收到變更不讀取，第一次載入就包含它", .timeLimit(.minutes(1)))
    func refreshRequested_從未載入_不讀取且首次載入包含變更() async {
        // Given
        let campaign = Campaign.fixture(id: "C1", name: "四月團")
        let reads = LockIsolated(0)
        let release = Signal()
        let changes = FakeLedgerChanges()
        let store = TestStore(initialState: CampaignLoadFeatureTestSupport.makeState()) {
            CampaignLoadFeature()
        } withDependencies: {
            $0.ledgerChangeClient = changes.client
            $0.campaignService.fetchCampaigns = {
                reads.withValue {
                    $0 += 1
                }
                await release.wait()
                return [campaign]
            }
        }

        // When
        changes.advance()
        await store.send(.refreshRequested(sequence: 1))
        #expect(reads.value == 0)
        await store.send(.loadRequested) {
            $0.$isLoading.withLock {
                $0 = true
            }
            $0.refreshGate.beginRead(sequence: 1)
        }
        release.send()

        // Then
        await store.receive(\.campaignsResponse) {
            $0.$isLoading.withLock {
                $0 = false
            }
            $0.$hasLoaded.withLock {
                $0 = true
            }
            $0.$campaigns.withLock {
                $0 = [campaign]
            }
        }
        await store.receive(\.delegate.contentApplied)
        await store.finish()
        #expect(reads.value == 1)
    }
}
