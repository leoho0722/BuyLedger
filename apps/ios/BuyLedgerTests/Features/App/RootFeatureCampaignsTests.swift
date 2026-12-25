//
//  RootFeatureCampaignsTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/10/3.
//

import ComposableArchitecture
import Foundation
import Testing

@testable import BuyLedger

/// `RootFeature` 的單元測試，以 `TestStore` 驗證開團更新、改名、刪除與收款切換時，訂單頁的開團與訂單如何同步
@MainActor
@Suite(
    .dependencies(TestEnvironment.fixDateEnvironment),
    .dependencies(LedgerChangeClient.keepUnchanged)
)
struct RootFeatureCampaignsTests {

    // MARK: - Properties

    /// 建立詳情固定替身的工廠
    private let details = MockCampaignDetailStoreFactory()

    /// 建立表單固定替身的工廠
    private let forms = MockCampaignEditFormStoreFactory()

    /// 驗證 Root 更新開團後，清單先前取得的共享引用仍讀到新的開團，不必重新取得
    @Test
    func campaigns_根功能更新開團_既有清單引用讀到新值() async {
        // Given
        let campaign = Campaign.fixture(id: "C1", name: "更新團", openDate: TestEnvironment.fixedNow)
        let initial = RootFeatureTestSupport.makeIsolatedRootState()
        let listCampaigns = initial.orders.list.$campaigns
        let outcome = CampaignLoadFeature.Outcome(campaigns: .success([campaign]), sequence: 0)
        let store = TestStore(initialState: initial) {
            RootFeature()
        }

        // When
        await store.send(.campaignLoad(.campaignsResponse(outcome))) {
            $0.campaignLoad.campaigns = [campaign]
            $0.campaignLoad.hasLoaded = true
            $0.orders.$campaigns.withLock {
                $0 = [campaign]
            }
        }

        // Then
        await store.finish()
        #expect(store.state.orders.campaigns == [campaign])
        #expect(store.state.orders.list.campaigns == [campaign])
        #expect(listCampaigns.wrappedValue == [campaign])
    }

    /// 驗證表單儲存改名後，訂單上的目標開團名稱換成新名稱，其餘開團與其他訂單維持不變，舊名稱前後的空白與換行不影響比對
    @Test
    func campaigns_表單儲存改名_同步更新多開團訂單() async {
        // Given
        let previousName = " \n三月日本團 \t"
        let multi = RootFeatureTestSupport.makeTestOrder(
            id: "T-CAMP",
            categories: ["美妝"],
            customerName: "客",
            campaignNames: ["三月日本團", "四月韓國團"]
        )
        let other = RootFeatureTestSupport.makeTestOrder(
            id: "OTHER",
            categories: ["服飾"],
            customerName: "其他客",
            campaignNames: ["四月韓國團"]
        )
        let expectedOrders = [
            RootFeatureTestSupport.rebuiltOrder(
                multi,
                campaignNames: ["三月日本團 (補)", "四月韓國團"]
            ),
            other,
        ]
        let cascade = OrdersCascadeRequest.campaignRenamed(from: previousName, to: "三月日本團 (補)")
        var initial = makeState(orders: [multi, other])
        initial.campaigns.presentation.presentForm(forms.makeHandle())
        let store = makeStore(initial)

        // When
        await store.send(
            .campaigns(
                .presentation(
                    .form(
                        .delegate(
                            .campaignRenamed(previousName: previousName, name: "三月日本團 (補)")
                        )
                    )
                )
            )
        ) {
            $0.orders.$orders.withLock {
                $0 = expectedOrders
            }
        }

        // Then
        await store.receive(\.campaigns.presentation.delegate.campaignRenamed)
        await store.receive(\.campaigns.delegate.campaignRenamed)
        await store.receive(\.orders.rootRequest.cascade, cascade)
        await store.receive(\.orders.writes.cascadeRequested, cascade)
        await store.finish()
        #expect(store.state.orders.orders == expectedOrders)
    }

    /// 驗證清單或詳情刪除開團後，訂單移除該團的歸屬，其餘開團與其他訂單維持不變
    ///
    /// - Parameter isFromDetail: 刪除是否由詳情發出
    @Test(arguments: [false, true])
    func campaigns_刪除開團_清除目標訂單的歸屬(isFromDetail: Bool) async {
        // Given
        let multi = RootFeatureTestSupport.makeTestOrder(
            id: "T-CAMP",
            categories: ["美妝"],
            customerName: "客",
            campaignNames: ["三月日本團", "四月韓國團"]
        )
        let other = RootFeatureTestSupport.makeTestOrder(
            id: "OTHER",
            categories: ["服飾"],
            customerName: "其他客",
            campaignNames: ["四月韓國團"]
        )
        let expectedOrders = [
            RootFeatureTestSupport.rebuiltOrder(multi, campaignNames: ["四月韓國團"]),
            other,
        ]
        let cascade = OrdersCascadeRequest.campaignDeleted("三月日本團")
        var initial = makeState(orders: [multi, other])
        initial.campaigns.showDetail(details.makeHandle(campaignID: "C1"))
        let store = makeStore(initial)
        let deletion: CampaignFeature.Action = isFromDetail
            ? .path(
                .element(id: 0, action: .detail(.delegate(.campaignDeleted(name: "三月日本團"))))
            )
            : .list(.delegate(.campaignDeleted(name: "三月日本團")))

        // When
        await store.send(.campaigns(deletion)) {
            $0.orders.$orders.withLock {
                $0 = expectedOrders
            }
        }

        // Then
        await store.receive(\.campaigns.delegate.campaignDeleted)
        await store.receive(\.orders.rootRequest.cascade, cascade)
        await store.receive(\.orders.writes.cascadeRequested, cascade)
        await store.finish()
        #expect(store.state.orders.orders == expectedOrders)
    }

    /// 驗證詳情切換收款時，由訂單寫入目標訂單一次，寫入回應後訂單來源更新，其他訂單維持不變
    ///
    /// - Parameter status: 要切換成的收款狀態
    @Test(arguments: [PaymentReceiptStatus.received, .pending])
    func campaigns_詳情切換收款_寫入目標訂單並更新訂單來源(status: PaymentReceiptStatus) async {
        // Given
        let order = RootFeatureTestSupport.rebuiltOrder(
            RootFeatureTestSupport.makeTestOrder(
                id: "BL-RS-TOGGLE",
                categories: ["美妝"],
                customerName: "收款測試",
                campaignNames: ["四月韓國團"]
            ),
            paymentReceiptStatus: status == .received ? .pending : .received
        )
        let other = RootFeatureTestSupport.makeTestOrder(
            id: "OTHER",
            category: "服飾",
            customerName: "其他客"
        )
        let toggled = RootFeatureTestSupport.rebuiltOrder(order, paymentReceiptStatus: status)
        let expectedOrders = [toggled, other]
        let requestedOrders = LockIsolated<[SeenOrder]>([])
        let requestedStatuses = LockIsolated<[PaymentReceiptStatus]>([])
        let release = AsyncStream<Void>.makeStream()
        var initial = makeState(orders: [order, other])
        initial.campaigns.showDetail(details.makeHandle(campaignID: "C1"))
        let store = makeStore(initial) {
            $0.orderService.updateReceiptStatus = { order, status in
                requestedOrders.withValue {
                    $0.append(order)
                }
                requestedStatuses.withValue {
                    $0.append(status)
                }
                var iterator = release.stream.makeAsyncIterator()
                _ = await iterator.next()
                return [toggled]
            }
        }

        // When
        await store.send(
            .campaigns(
                .path(
                    .element(
                        id: 0,
                        action: .detail(
                            .delegate(
                                .receiptStatusToggleRequested(
                                    orderID: "BL-RS-TOGGLE",
                                    status: status
                                )
                            )
                        )
                    )
                )
            )
        )

        // Then
        await store.receive(\.campaigns.delegate.receiptStatusToggled)
        await store.receive(\.orders.rootRequest.receiptStatusChange)
        await store.receive(\.orders.writes.receiptToggleRequested) {
            $0.orders.writes.pendingWriteCounts = ["BL-RS-TOGGLE": 1]
        }
        release.continuation.finish()
        await store.receive(\.orders.writes.receiptResponse) {
            $0.orders.writes.pendingWriteCounts = [:]
            $0.orders.$orders.withLock {
                $0 = expectedOrders
            }
        }
        await store.finish()
        #expect(requestedOrders.value == [SeenOrder(id: "BL-RS-TOGGLE", status: .purchased)])
        #expect(requestedStatuses.value == [status])
        #expect(store.state.orders.orders == expectedOrders)
    }

    /// 驗證切到其他分頁再切回開團時，只改變目前分頁，已推入的詳情與只看未收款都保留
    @Test
    func tabSelected_由訂單切回開團_詳情與未收款篩選維持原樣() async {
        // Given
        var initial = makeState(orders: [])
        initial.selectedTab = .campaigns
        initial.campaigns.isShowingUnpaidOnly = true
        initial.campaigns.showDetail(details.makeHandle(campaignID: "C1"))
        let store = makeStore(initial)

        // When
        await store.send(.view(.tabSelected(.orders))) {
            $0.selectedTab = .orders
        }
        await store.send(.view(.tabSelected(.campaigns))) {
            $0.selectedTab = .campaigns
        }

        // Then
        await store.finish()
        #expect(store.state.campaigns.detailCampaignID == "C1")
        #expect(store.state.campaigns.isShowingUnpaidOnly)
        #expect(details.closeCounts == [0])
    }
}

// MARK: - Private Method

private extension RootFeatureCampaignsTests {

    /// 建立已放入開團清單元素的根狀態
    ///
    /// - Parameter orders: 已載入的訂單
    /// - Returns: 使用獨立記憶體儲存的根狀態
    func makeState(orders: [LedgerOrder]) -> RootFeature.State {
        var state = RootFeatureTestSupport.makeIsolatedRootState {
            CampaignIntegrationTestSupport.makeRootState(campaigns: [], orders: orders)
        }
        RootFeatureTestSupport.placeTabStores(in: &state)
        return state
    }

    /// 建立根功能的測試 `store`
    ///
    /// - Parameters:
    ///   - initial: 一開始的根狀態
    ///   - prepareDependencies: 替換依賴的操作，預設不替換
    /// - Returns: 使用指定狀態的測試 `store`
    func makeStore(
        _ initial: RootFeature.State,
        prepareDependencies: (inout DependencyValues) -> Void = { _ in }
    ) -> TestStoreOf<RootFeature> {
        TestStore(initialState: initial) {
            RootFeature()
        } withDependencies: {
            prepareDependencies(&$0)
        }
    }
}
