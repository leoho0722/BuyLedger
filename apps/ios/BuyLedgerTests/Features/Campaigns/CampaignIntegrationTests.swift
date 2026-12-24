//
//  CampaignIntegrationTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/5/30.
//

import ComposableArchitecture
import Foundation
import Testing

@testable import BuyLedger

/// `RootFeature` 的單元測試，涵蓋開團載入與訂單投影同步到各頁
@MainActor
@Suite(.dependencies(LedgerChangeClient.keepUnchanged))
struct CampaignIntegrationTests {

    /// 驗證列表出現時由服務載入一次開團，載入結果同步到開團、訂單、總覽與分析的開團副本
    @Test(.dependencies(TestEnvironment.fixDateEnvironment))
    func campaigns_列表出現並載入開團_同步各頁開團副本() async {
        // Given
        let loaded = [
            Campaign(
                id: "C1",
                name: "團",
                openDate: TestEnvironment.fixedNow,
                closeDate: nil,
                status: .ongoing,
                settledDate: nil,
                notes: ""
            ),
        ]
        let fetches = LockIsolated(0)
        let store = TestStore(initialState: RootFeature.State()) {
            RootFeature()
        } withDependencies: {
            $0.campaignService.fetchCampaigns = {
                fetches.withValue {
                    $0 += 1
                }
                return loaded
            }
        }

        // When
        let loading = await store.send(.campaigns(.list(.view(.task)))) {
            $0.campaigns.list.dateContext = CampaignDateContext(
                now: TestEnvironment.fixedNow,
                calendar: TestEnvironment.fixedCalendar()
            )
            $0.campaigns.load.$isLoading.withLock {
                $0 = true
            }
        }

        // Then
        await loading.finish()
        await store.receive(\.campaigns.list.delegate.loadRequested) {
            $0.campaigns.$campaigns.withLock {
                $0 = loaded
            }
            $0.orders.$campaigns.withLock {
                $0 = loaded
            }
            $0.campaigns.load.$isLoading.withLock {
                $0 = false
            }
            $0.campaigns.load.$hasLoaded.withLock {
                $0 = true
            }
        }
        await store.receive(\.campaigns.load.loadRequested) {
            $0.campaigns.load.refreshGate.beginRead(sequence: 0)
        }
        await store.receive(\.campaigns.load.campaignsResponse) {
            $0.dashboard.campaigns = loaded
            $0.insights.campaigns = loaded
        }
        await store.receive(\.campaigns.load.delegate.contentApplied)
        await store.finish()
        #expect(fetches.value == 1)
        #expect(store.state.campaigns.campaigns == loaded)
        #expect(store.state.orders.campaigns == loaded)
        #expect(store.state.dashboard.campaigns == loaded)
        #expect(store.state.insights.campaigns == loaded)
    }

    /// 驗證訂單投影更新後，開團摘要的訂單數與應收金額隨之更新
    ///
    /// - Throws: 初始摘要與第一筆訂單不符時由 `try #require` 丟出
    @Test
    func orders_訂單投影更新_同步開團摘要() async throws {
        // Given
        let firstOrder = LedgerOrder.fixture(
            id: "O1",
            customer: LedgerCustomer(name: "客戶", initials: "XX", tier: .regular),
            status: .confirmed,
            currency: .twd,
            date: Date(timeIntervalSince1970: 1_777_507_200),
            items: [
                LedgerOrderItem(
                    id: UUID(0),
                    name: "item",
                    quantity: 1,
                    unitPrice: 0
                ),
            ],
            itemCost: 0,
            domesticShipping: 0,
            internationalShipping: 0,
            foreignDomesticShipping: 0,
            chargedAmount: 500,
            cardlessDeductionAmount: 0,
            cardlessSupplementAmount: 0,
            orderSource: "",
            categories: [],
            paymentMethod: "",
            notes: "",
            reconciliationStatus: "",
            campaignNames: ["四月團"],
            paymentReceiptStatus: .pending,
            photos: [],
            mergedSourceIDs: []
        )
        let secondOrder = LedgerOrder.fixture(
            id: "O2",
            customer: LedgerCustomer(name: "客戶", initials: "XX", tier: .regular),
            status: .confirmed,
            currency: .twd,
            date: Date(timeIntervalSince1970: 1_777_507_200),
            items: [
                LedgerOrderItem(
                    id: UUID(0),
                    name: "item",
                    quantity: 1,
                    unitPrice: 0
                ),
            ],
            itemCost: 0,
            domesticShipping: 0,
            internationalShipping: 0,
            foreignDomesticShipping: 0,
            chargedAmount: 300,
            cardlessDeductionAmount: 0,
            cardlessSupplementAmount: 0,
            orderSource: "",
            categories: [],
            paymentMethod: "",
            notes: "",
            reconciliationStatus: "",
            campaignNames: ["四月團"],
            paymentReceiptStatus: .pending,
            photos: [],
            mergedSourceIDs: []
        )
        let initial = RootFeature.State()
        initial.orders.$orders.withLock {
            $0 = [firstOrder]
        }
        initial.campaigns.$orders.withLock {
            $0 = [firstOrder]
        }

        let store = TestStore(initialState: initial) {
            RootFeature()
        }
        let summaryBeforeSync = CampaignSummary(
            campaignName: "四月團",
            orders: store.state.campaigns.orders
        )

        try #require(summaryBeforeSync.orderCount == 1)
        try #require(summaryBeforeSync.receivables == 500)

        let updatedOrders = [firstOrder, secondOrder]
        let outcome = OrdersLoadFeature.Outcome(orders: .success(updatedOrders), sequence: 0)

        // When
        await store.send(.orders(.load(.loadResponse(outcome)))) {
            $0.orders.$orders.withLock {
                $0 = updatedOrders
            }
            $0.orders.load.$hasLoaded.withLock {
                $0 = true
            }
            $0.campaigns.$orders.withLock {
                $0 = updatedOrders
            }
            $0.dashboard.orders = updatedOrders
            $0.dashboard.loadState = .loaded
            $0.insights.orders = updatedOrders
            $0.insights.loadState = .loaded
        }
        await store.receive(\.orders.load.delegate.contentApplied)

        // Then
        #expect(store.state.campaigns.orders == updatedOrders)
        let summaryAfterSync = CampaignSummary(
            campaignName: "四月團",
            orders: store.state.campaigns.orders
        )
        #expect(summaryAfterSync.orderCount == 2)
        #expect(summaryAfterSync.receivables == 800)
    }

    /// 驗證根功能切分頁只改目前分頁，開團已推入的詳情與只看未收款開關不重設，切回時畫面照舊
    @Test
    func tabSelected_由訂單切回開團_詳情與未收款篩選維持原樣() async {
        // Given
        let campaign = Campaign.fixture(id: "C1", name: "四月團")
        var initial = RootFeature.State()
        initial.selectedTab = .orders
        initial.campaigns.$campaigns.withLock {
            $0 = [campaign]
        }
        initial.campaigns.showDetail(campaignID: "C1")
        initial.campaigns.$isShowingUnpaidOnly.withLock {
            $0 = true
        }
        let store = TestStore(initialState: initial) {
            RootFeature()
        }

        // When
        await store.send(.view(.tabSelected(.campaigns))) {
            $0.selectedTab = .campaigns
        }

        // Then
        #expect(store.state.campaigns.path.count == 1)
        #expect(store.state.campaigns.path.first?.detail?.campaignID == "C1")
        #expect(store.state.campaigns.isShowingUnpaidOnly == true)
    }

    /// 驗證列表載入完成時，已選取的開團不在載入結果中，該開團的詳情隨載入完成被清除
    @Test(.dependencies(TestEnvironment.fixDateEnvironment))
    func campaigns_已選取開團不在載入結果_載入完成後清除詳情() async {
        // Given
        let campaign = Campaign.fixture(id: "C1", name: "四月團")
        let loaded = [Campaign.fixture(id: "C2", name: "五月團")]
        let fetches = LockIsolated(0)
        var initial = RootFeature.State()
        initial.campaigns.$campaigns.withLock {
            $0 = [campaign]
        }
        initial.campaigns.showDetail(campaignID: "C1")
        let store = TestStore(initialState: initial) {
            RootFeature()
        } withDependencies: {
            $0.campaignService.fetchCampaigns = {
                fetches.withValue {
                    $0 += 1
                }
                return loaded
            }
        }

        // When
        let loading = await store.send(.campaigns(.list(.view(.task)))) {
            $0.campaigns.list.dateContext = CampaignDateContext(
                now: TestEnvironment.fixedNow,
                calendar: TestEnvironment.fixedCalendar()
            )
            $0.campaigns.load.$isLoading.withLock {
                $0 = true
            }
        }

        // Then
        await loading.finish()
        await store.receive(\.campaigns.list.delegate.loadRequested) {
            $0.campaigns.$campaigns.withLock {
                $0 = loaded
            }
            $0.orders.$campaigns.withLock {
                $0 = loaded
            }
            $0.campaigns.load.$isLoading.withLock {
                $0 = false
            }
            $0.campaigns.load.$hasLoaded.withLock {
                $0 = true
            }
        }
        await store.receive(\.campaigns.load.loadRequested) {
            $0.campaigns.load.refreshGate.beginRead(sequence: 0)
        }
        await store.receive(\.campaigns.load.campaignsResponse) {
            $0.dashboard.campaigns = loaded
            $0.insights.campaigns = loaded
        }
        await store.receive(\.campaigns.load.delegate.contentApplied) {
            $0.campaigns.path.removeAll()
        }
        await store.finish()
        #expect(fetches.value == 1)
        #expect(store.state.campaigns.path.isEmpty)
    }

    /// 驗證列表載入完成時，已選取的開團仍在載入結果中 (清單同時新增其他開團)，該開團的詳情於載入完成後保留
    @Test(.dependencies(TestEnvironment.fixDateEnvironment))
    func campaigns_已選取開團仍在載入結果_載入完成後保留詳情() async {
        // Given
        let campaign = Campaign.fixture(id: "C1", name: "四月團")
        let loaded = [campaign, Campaign.fixture(id: "C2", name: "五月團")]
        let fetches = LockIsolated(0)
        let initial = RootFeature.State()
        initial.campaigns.$campaigns.withLock {
            $0 = [campaign]
        }
        let store = TestStore(initialState: initial) {
            RootFeature()
        } withDependencies: {
            $0.campaignService.fetchCampaigns = {
                fetches.withValue {
                    $0 += 1
                }
                return loaded
            }
        }
        // 以 action 建立詳情：堆疊的 dismiss effect 隨這次 send 啟動，不掛在下方的載入 send 底下
        await store.send(.campaigns(.view(.detailSelectionChanged("C1")))) {
            $0.campaigns.path.append(
                CampaignFeatureTestSupport.detailPath("C1", in: initial.campaigns)
            )
        }

        // When
        let loading = await store.send(.campaigns(.list(.view(.task)))) {
            $0.campaigns.list.dateContext = CampaignDateContext(
                now: TestEnvironment.fixedNow,
                calendar: TestEnvironment.fixedCalendar()
            )
            $0.campaigns.load.$isLoading.withLock {
                $0 = true
            }
        }

        // Then
        await loading.finish()
        await store.receive(\.campaigns.list.delegate.loadRequested) {
            $0.campaigns.$campaigns.withLock {
                $0 = loaded
            }
            $0.orders.$campaigns.withLock {
                $0 = loaded
            }
            $0.campaigns.load.$isLoading.withLock {
                $0 = false
            }
            $0.campaigns.load.$hasLoaded.withLock {
                $0 = true
            }
        }
        await store.receive(\.campaigns.load.loadRequested) {
            $0.campaigns.load.refreshGate.beginRead(sequence: 0)
        }
        await store.receive(\.campaigns.load.campaignsResponse) {
            $0.dashboard.campaigns = loaded
            $0.insights.campaigns = loaded
        }
        await store.receive(\.campaigns.load.delegate.contentApplied)
        await store.finish()
        #expect(fetches.value == 1)
        #expect(store.state.campaigns.path.count == 1)
        #expect(store.state.campaigns.path.first?.detail?.campaignID == "C1")
    }
}
