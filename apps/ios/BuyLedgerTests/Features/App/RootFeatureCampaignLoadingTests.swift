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

/// `RootFeature` 的單元測試，以 TestStore 驗證啟動與訂單分頁同時載入時，過期開團只自動結單一次
@MainActor
@Suite(
    .dependencies(TestEnvironment.fixDateEnvironment),
    .dependencies(LedgerChangeClient.keepUnchanged)
)
struct RootFeatureCampaignLoadingTests {

    /// 驗證啟動載入與訂單分頁載入同時進行時，開團只載入一次，過期的開團自動結單並寫回一次，寫完後重讀
    @Test
    func orders_啟動與訂單分頁同時載入_過期開團只結單一次() async {
        // Given
        let overdue = Campaign.fixture(
            id: "march",
            name: "三月日本團",
            closeDate: Date(timeIntervalSince1970: 1_776_643_200),
            status: .ongoing
        )
        var closed = overdue
        closed.status = .closed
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
        let store = TestStore(initialState: RootFeatureTestSupport.makeIsolatedRootState()) {
            RootFeature()
        } withDependencies: {
            $0.campaignService.fetchCampaigns = { [closed] in
                let call = reads.withValue {
                    $0 += 1
                    return $0
                }
                guard call == 1 else {
                    return [closed]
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
        await store.send(.view(.task)) {
            $0.campaigns.load.$isLoading.withLock {
                $0 = true
            }
        }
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
        await store.receive(\.more.catalogLoadRequested)
        await store.receive(\.more.catalog.loadRequested) {
            $0.more.catalog.isLoading = true
        }
        await store.receive(\.more.catalog.catalogResponse, failedOutcome) {
            $0.more.catalog.isLoading = false
        }
        await RootFeatureTestSupport.receiveCatalogFinished(in: store, shouldLoadOrders: false)
        campaignRelease.continuation.finish()
        await store.receive(\.campaigns.load.campaignsResponse) {
            $0.campaigns.load.$isLoading.withLock {
                $0 = false
            }
            $0.campaigns.load.$hasLoaded.withLock {
                $0 = true
            }
            $0.campaigns.$campaigns.withLock {
                $0 = [closed]
            }
            $0.orders.$campaigns.withLock {
                $0 = [closed]
            }
            $0.dashboard.campaigns = [closed]
            $0.insights.campaigns = [closed]
            $0.campaigns.load.refreshGate.isHoldingRefreshes = true
        }
        await store.receive(\.campaigns.load.delegate.contentApplied)
        await store.receive(\.campaigns.load.autoCloseResponse) {
            $0.campaigns.load.refreshGate.isHoldingRefreshes = false
        }
        await store.receive(\.campaigns.load.campaignsResponse)
        await store.receive(\.campaigns.load.delegate.contentApplied)
        orderRelease.continuation.finish()
        await store.receive(\.orders.load.loadResponse) {
            $0.orders.load.$isLoading.withLock {
                $0 = false
            }
            $0.orders.load.$hasLoaded.withLock {
                $0 = true
            }
            $0.dashboard.loadState = .loaded
            $0.insights.loadState = .loaded
        }
        await store.receive(\.orders.load.delegate.contentApplied)
        currencyRelease.continuation.finish()
        await store.receive(\.launch.currencyCodesResponse.success, [])
        await store.finish()
        #expect(reads.value == 2)
        #expect(lookupReads.value == 2)
        #expect(saved.value.count == 1)
        #expect(saved.value == [closed])
        #expect(store.state.orders.campaigns == [closed])
        #expect(store.state.dashboard.campaigns == [closed])
        #expect(store.state.insights.campaigns == [closed])
    }
}
