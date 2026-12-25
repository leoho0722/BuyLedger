//
//  CampaignLoadFeatureTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import ComposableArchitecture
import Foundation
import Testing

@testable import BuyLedger

/// `CampaignLoadFeature` 的單元測試，以 `TestStore` 驗證載入、失敗後重試、變更後重新讀取，以及只讀不寫
@MainActor
@Suite(
    .dependencies(TestEnvironment.fixDateEnvironment),
    .dependencies(LedgerChangeClient.keepUnchanged)
)
struct CampaignLoadFeatureTests {

    /// 驗證讀取途中再次要求時只讀一次，過了結單日期的開團照讀到的狀態保留，沒有寫入
    @Test("重複要求只讀一次，過期的開團不結單也不寫入")
    func loadRequested_重複要求且有過期開團_只讀一次且不寫入() async {
        // Given
        let overdue = Campaign.fixture(
            id: "march",
            name: "三月日本團",
            closeDate: Date(timeIntervalSince1970: 1_776_643_200),
            status: .ongoing
        )
        let reads = LockIsolated(0)
        let writes = LockIsolated(0)
        let release = AsyncStream<Void>.makeStream()
        let store = TestStore(initialState: CampaignLoadFeature.State()) {
            CampaignLoadFeature()
        } withDependencies: {
            $0.campaignService.fetchCampaigns = {
                reads.withValue {
                    $0 += 1
                }
                var iterator = release.stream.makeAsyncIterator()
                _ = await iterator.next()
                return [overdue]
            }
            $0.campaignService.saveCampaign = { _ in
                writes.withValue {
                    $0 += 1
                }
            }
        }

        // When
        await store.send(.loadRequested) {
            $0.isLoading = true
            $0.refreshGate.beginRead(sequence: 0)
        }
        await store.send(.loadRequested)
        release.continuation.finish()

        // Then
        await store.receive(\.campaignsResponse) {
            $0.isLoading = false
            $0.hasLoaded = true
            $0.campaigns = [overdue]
        }
        await store.finish()
        #expect(reads.value == 1)
        #expect(writes.value == 0)
    }

    /// 驗證第一次讀取失敗時保留目前的開團，下一次要求會再讀
    @Test("讀取失敗時保留目前的開團，之後可以再讀")
    func loadRequested_讀取失敗後再次要求_保留內容並再讀一次() async {
        // Given
        let previous = Campaign.fixture(id: "C1", name: "四月韓國團")
        let latest = Campaign.fixture(id: "C2", name: "五月日本團")
        let reads = LockIsolated(0)
        let fetch: CampaignService.FetchCampaigns = { () throws(PersistenceError) in
            let read = reads.withValue {
                $0 += 1
                return $0
            }
            guard read > 1 else {
                throw .fetchFailed(underlying: TestErrors.makeUnderlyingError(message: "read"))
            }
            return [latest]
        }
        var initial = CampaignLoadFeature.State()
        initial.campaigns = [previous]
        let store = TestStore(initialState: initial) {
            CampaignLoadFeature()
        } withDependencies: {
            $0.campaignService.fetchCampaigns = fetch
        }

        // When
        await store.send(.loadRequested) {
            $0.isLoading = true
            $0.refreshGate.beginRead(sequence: 0)
        }
        await store.receive(\.campaignsResponse) {
            $0.isLoading = false
            $0.hasFirstLoadFailed = true
        }
        let campaignsAfterFailure = store.state.campaigns
        await store.send(.loadRequested) {
            $0.isLoading = true
            $0.hasFirstLoadFailed = false
        }

        // Then
        await store.receive(\.campaignsResponse) {
            $0.isLoading = false
            $0.hasLoaded = true
            $0.campaigns = [latest]
        }
        await store.finish()
        #expect(campaignsAfterFailure == [previous])
        #expect(reads.value == 2)
    }

    /// 驗證已載入後再次要求時不讀取
    ///
    /// - Note: 沒有替換 `campaignService`，讀取時測試會失敗
    @Test("已載入後再次要求不讀取")
    func loadRequested_已載入_不讀取() async {
        // Given
        var initial = CampaignLoadFeature.State()
        initial.hasLoaded = true
        let store = TestStore(initialState: initial) {
            CampaignLoadFeature()
        }

        // When
        await store.send(.loadRequested)

        // Then
        await store.finish()
        #expect(!store.state.isLoading)
    }

    // spectra-scenario: shared-presentation-store / A change during the first load
    /// 驗證第一次讀取途中收到變更時，先套用這次的結果或失敗，再重新讀取一次
    ///
    /// - Parameter isFirstReadFailing: 第一次讀取是否失敗
    @Test("第一次讀取途中收到變更時，讀完後再讀一次", .timeLimit(.minutes(1)), arguments: [false, true])
    func refreshRequested_第一次讀取途中收到變更_讀完後再讀一次(isFirstReadFailing: Bool) async {
        // Given
        let campaign = Campaign.fixture(id: "C1", name: "四月韓國團")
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
        let store = TestStore(initialState: CampaignLoadFeature.State()) {
            CampaignLoadFeature()
        } withDependencies: {
            $0.ledgerChangeClient = changes.client
            $0.campaignService.fetchCampaigns = fetch
        }
        await store.send(.loadRequested) {
            $0.isLoading = true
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
            $0.isLoading = false
            $0.hasLoaded = !isFirstReadFailing
            $0.hasFirstLoadFailed = isFirstReadFailing
            $0.refreshGate.beginRead(sequence: 1)
        }
        secondRelease.send()
        await store.receive(\.campaignsResponse) {
            $0.hasLoaded = true
            $0.hasFirstLoadFailed = false
            $0.campaigns = [campaign]
        }
        await store.finish()
        #expect(reads.value == 2)
    }

    // spectra-scenario: shared-presentation-store / A change before anything was loaded
    /// 驗證從未載入時收到變更不讀取，之後的第一次載入包含這筆變更
    @Test("還沒載入過時收到變更不讀取，第一次載入就包含它", .timeLimit(.minutes(1)))
    func refreshRequested_從未載入_不讀取且首次載入包含變更() async {
        // Given
        let campaign = Campaign.fixture(id: "C1", name: "四月韓國團")
        let reads = LockIsolated(0)
        let release = Signal()
        let changes = FakeLedgerChanges()
        let store = TestStore(initialState: CampaignLoadFeature.State()) {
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
        let readsBeforeLoading = reads.value
        await store.send(.loadRequested) {
            $0.isLoading = true
            $0.refreshGate.beginRead(sequence: 1)
        }
        release.send()

        // Then
        await store.receive(\.campaignsResponse) {
            $0.isLoading = false
            $0.hasLoaded = true
            $0.campaigns = [campaign]
        }
        await store.finish()
        #expect(readsBeforeLoading == 0)
        #expect(reads.value == 1)
    }

    /// 驗證載入後收到變更時重新讀取，讀取失敗時保留目前的開團
    ///
    /// - Parameter isFailing: 重新讀取是否失敗
    @Test("載入後收到變更時重新讀取，失敗時保留內容", .timeLimit(.minutes(1)), arguments: [false, true])
    func refreshRequested_載入後收到變更_重新讀取(isFailing: Bool) async {
        // Given
        let previous = Campaign.fixture(id: "C1", name: "四月韓國團")
        let latest = Campaign.fixture(id: "C1", name: "四月首爾團")
        let changes = FakeLedgerChanges()
        let fetch: CampaignService.FetchCampaigns = { () throws(PersistenceError) in
            guard !isFailing else {
                throw .fetchFailed(underlying: TestErrors.makeUnderlyingError(message: "read"))
            }
            return [latest]
        }
        var initial = CampaignLoadFeature.State()
        initial.campaigns = [previous]
        initial.hasLoaded = true
        initial.refreshGate.beginRead(sequence: 0)
        let store = TestStore(initialState: initial) {
            CampaignLoadFeature()
        } withDependencies: {
            $0.ledgerChangeClient = changes.client
            $0.campaignService.fetchCampaigns = fetch
        }

        // When
        changes.advance()
        await store.send(.refreshRequested(sequence: 1)) {
            $0.refreshGate.beginRead(sequence: 1)
        }

        // Then
        await store.receive(\.campaignsResponse) {
            if isFailing {
                // 讀取失敗後不記得讀到哪裡，下一次變更一定會再讀
                _ = $0.refreshGate.finishRead(
                    sequence: 1,
                    currentSequence: 1,
                    isFirstLoad: false,
                    isSuccess: false
                )
            } else {
                $0.campaigns = [latest]
            }
        }
        await store.finish()
        #expect(store.state.campaigns == [isFailing ? previous : latest])
    }
}
