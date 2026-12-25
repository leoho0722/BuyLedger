//
//  RootFeatureCampaignLoadingTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/10/8.
//

import ComposableArchitecture
import Foundation
import Testing

@testable import BuyLedger

/// `RootFeature` 的單元測試，以 `TestStore` 驗證開團只讀取不寫入，同時要求時只讀一次，第一次失敗後重新整理會再讀
@MainActor
@Suite(
    .dependencies(TestEnvironment.fixDateEnvironment),
    .dependencies(LedgerChangeClient.keepUnchanged)
)
struct RootFeatureCampaignLoadingTests {

    /// 驗證啟動與訂單分頁同時要求載入時，開團只讀取一次，過期的開團照讀到的狀態投影而且不寫入
    @Test
    func orders_啟動與訂單分頁同時載入_開團只讀一次且不寫入() async {
        // Given
        let overdue = Campaign.fixture(
            id: "march",
            name: "三月日本團",
            closeDate: Date(timeIntervalSince1970: 1_776_643_200),
            status: .ongoing
        )
        let reads = LockIsolated(0)
        let saved = LockIsolated<[Campaign]>([])
        let campaignRelease = AsyncStream<Void>.makeStream()
        let orderRelease = AsyncStream<Void>.makeStream()
        let currencyRelease = AsyncStream<Void>.makeStream()
        let catalogRelease = AsyncStream<Void>.makeStream()
        let lookupReads = LockIsolated(0)
        let failedLookups = LookupCatalogReadResult(
            catalog: LookupCatalog(),
            failedKinds: Set(LookupCatalogKind.allCases)
        )
        var initial = RootFeatureTestSupport.makeIsolatedRootState()
        RootFeatureTestSupport.placeTabStores(in: &initial)
        let store = TestStore(initialState: initial) {
            RootFeature()
        } withDependencies: {
            $0.campaignService.fetchCampaigns = {
                reads.withValue {
                    $0 += 1
                }
                var iterator = campaignRelease.stream.makeAsyncIterator()
                _ = await iterator.next()
                return [overdue]
            }
            $0.campaignService.saveCampaign = { campaign in
                saved.withValue {
                    $0.append(campaign)
                }
            }
            $0.orderService.fetchOrders = {
                var iterator = orderRelease.stream.makeAsyncIterator()
                _ = await iterator.next()
                return []
            }
            $0.currencyMetadataService.refreshIfStale = { _ in
                var iterator = currencyRelease.stream.makeAsyncIterator()
                _ = await iterator.next()
                return false
            }
            $0.currencyMetadataService.fetchCodes = {
                []
            }
            $0.migrationService.send = { _ in }
            $0.significantTimeChangeService.changes = {
                AsyncStream {
                    $0.finish()
                }
            }
            let fetchCatalog: LookupService.FetchCatalog = {
                lookupReads.withValue {
                    $0 += 1
                }
                var iterator = catalogRelease.stream.makeAsyncIterator()
                _ = await iterator.next()
                return LookupCatalogReadResult(
                    catalog: LookupCatalog(),
                    failedKinds: Set(LookupCatalogKind.allCases)
                )
            }
            $0.lookupService.fetchCatalog = fetchCatalog
        }

        // 執行中的開團讀取無法由狀態旗標建立，需先啟動 effect 才能驗證同時請求不會重讀
        await store.send(.view(.task))
        await RootFeatureTestSupport.receiveLaunchCatalogRequests(
            in: store,
            shouldLoadCampaigns: true
        )
        catalogRelease.continuation.finish()
        let failedOutcome = LookupCatalogFeature.Outcome(result: failedLookups, sequence: 0)
        await store.receive(\.more.catalog.catalogResponse, failedOutcome) {
            $0.more.catalog.isLoading = false
            $0.orders.load.$isLoading.withLock {
                $0 = true
            }
        }
        await RootFeatureTestSupport.receiveCatalogFinished(in: store)

        // When
        await store.send(.orders(.list(.view(.task)))) {
            $0.orders.list.dateContext = OrderDateContext(
                now: TestEnvironment.fixedNow,
                calendar: TestEnvironment.fixedCalendar()
            )
        }

        // Then
        await store.receive(\.orders.list.delegate.loadRequested)
        await store.receive(\.orders.delegate.loadRequested)
        await store.receive(\.campaignLoad.loadRequested)
        await store.receive(\.more.catalogLoadRequested)
        await store.receive(\.more.catalog.loadRequested) {
            $0.more.catalog.isLoading = true
        }
        await store.receive(\.more.catalog.catalogResponse, failedOutcome) {
            $0.more.catalog.isLoading = false
        }
        await RootFeatureTestSupport.receiveCatalogFinished(in: store, shouldLoadOrders: false)
        campaignRelease.continuation.finish()
        await store.receive(\.campaignLoad.campaignsResponse) {
            $0.campaignLoad.isLoading = false
            $0.campaignLoad.hasLoaded = true
            $0.campaignLoad.campaigns = [overdue]
            $0.orders.$campaigns.withLock {
                $0 = [overdue]
            }
        }
        orderRelease.continuation.finish()
        await store.receive(\.orders.load.loadResponse) {
            $0.orders.load.$isLoading.withLock {
                $0 = false
            }
            $0.orders.load.$hasLoaded.withLock {
                $0 = true
            }
        }
        await store.receive(\.orders.load.delegate.contentApplied)
        currencyRelease.continuation.finish()
        await store.receive(\.launch.currencyCodesResponse.success, [])
        await store.finish()
        #expect(reads.value == 1)
        #expect(lookupReads.value == 2)
        #expect(saved.value.isEmpty)
        #expect(store.state.orders.campaigns == [overdue])
    }

    /// 驗證開團第一次讀取失敗後，總覽或分析要求重新整理時再讀一次，成功後同步訂單頁的開團
    ///
    /// - Parameter source: 送出重新整理的分頁
    @Test(arguments: [RootTab.dashboard, .insights])
    func refresh_開團第一次讀取失敗後_再讀一次並同步訂單頁(source: RootTab) async {
        // Given
        let campaign = Campaign.fixture(id: "C1", name: "四月韓國團")
        let reads = LockIsolated(0)
        let release = AsyncStream<Void>.makeStream()
        var initial = RootFeatureTestSupport.makeIsolatedRootState()
        initial.orders.load.$hasLoaded.withLock {
            $0 = true
        }
        initial.more.catalog.hasLoaded = true
        initial.campaignLoad.isLoading = true
        let failure = CampaignLoadFeature.Outcome(
            campaigns: .failure(
                .fetchFailed(underlying: TestErrors.makeUnderlyingError(message: "campaigns"))
            ),
            sequence: 0
        )
        let store = TestStore(initialState: initial) {
            RootFeature()
        } withDependencies: {
            $0.campaignService.fetchCampaigns = {
                reads.withValue {
                    $0 += 1
                }
                var iterator = release.stream.makeAsyncIterator()
                _ = await iterator.next()
                return [campaign]
            }
        }
        await store.send(.campaignLoad(.campaignsResponse(failure))) {
            $0.campaignLoad.isLoading = false
            $0.campaignLoad.hasFirstLoadFailed = true
        }

        // When
        await store.send(
            source == .insights
                ? .insightsOutput(.refreshRequested)
                : .dashboardOutput(.refreshRequested)
        )

        // Then
        await store.receive(\.campaignLoad.loadRequested) {
            $0.campaignLoad.isLoading = true
            $0.campaignLoad.hasFirstLoadFailed = false
            $0.campaignLoad.refreshGate.beginRead(sequence: 0)
        }
        await store.receive(\.more.catalogLoadRequested)
        await store.receive(\.more.catalog.loadRequested)
        await RootFeatureTestSupport.receiveCatalogFinished(in: store, shouldLoadOrders: false)
        release.continuation.finish()
        await store.receive(\.campaignLoad.campaignsResponse) {
            $0.campaignLoad.isLoading = false
            $0.campaignLoad.hasLoaded = true
            $0.campaignLoad.campaigns = [campaign]
            $0.orders.$campaigns.withLock {
                $0 = [campaign]
            }
        }
        await store.finish()
        #expect(reads.value == 1)
    }
}
