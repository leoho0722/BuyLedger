//
//  OrdersCoordinatorDetailTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedPresentation
import SwiftUI
import Testing

@testable import BuyLedger

/// `OrdersCoordinator` 開啟、保留與收合詳情的單元測試
@MainActor
@Suite(.timeLimit(.hangLimit))
struct OrdersCoordinatorDetailTests {

    /// 資料可以使用的訂單分頁
    private let environment = OrdersCoordinatorTestEnvironment()

    /// 驗證在清單選取訂單時開啟它的詳情
    @Test("選取訂單時開啟它的詳情")
    func selectOrder_選取訂單_開啟詳情() {
        // When
        coordinator.selectOrder(environment.firstOrderID)

        // Then
        #expect(coordinator.selectedOrderID == environment.firstOrderID)
        #expect(coordinator.path.count == 1)
        #expect(environment.stores.orderDetail.requests == [environment.firstOrderID])
    }

    /// 驗證清單的綁定寫入選取之後立刻讀得到新的值，寫入 `nil` 時回到清單；讀到舊的值時清單會取消選取
    @Test("清單的綁定寫入選取之後立刻讀得到新的值")
    func listSelection_寫入選取_立刻讀到新的值() {
        // Given
        let selection = coordinator.listSelection.binding

        // When
        let initial = selection.wrappedValue
        selection.wrappedValue = environment.firstOrderID
        let selected = selection.wrappedValue
        selection.wrappedValue = nil

        // Then
        #expect(initial == nil)
        #expect(selected == environment.firstOrderID)
        #expect(selection.wrappedValue == nil)
        #expect(coordinator.path.isEmpty)
    }

    /// 驗證再選同一筆訂單時保留原本的詳情，不建立新的 Store
    @Test("再選同一筆訂單時保留原本的詳情")
    func selectOrder_已經開著同一筆_保留原本的詳情() {
        // Given
        coordinator.selectOrder(environment.firstOrderID)
        let path = coordinator.path

        // When
        coordinator.selectOrder(environment.firstOrderID)

        // Then
        #expect(coordinator.path == path)
        #expect(environment.stores.orderDetail.closeCounts == [0])
    }

    // spectra-scenario: navigation-path-integrity / The same order survives both directions of a resize
    /// 驗證選另一筆訂單時取代目前的詳情並關閉它的 Store，不會疊加；寬版與窄版共用這一份路徑
    @Test("選另一筆訂單時取代目前的詳情")
    func selectOrder_選另一筆_取代目前的詳情() {
        // Given
        coordinator.selectOrder(environment.firstOrderID)

        // When
        coordinator.selectOrder(environment.secondOrderID)

        // Then
        #expect(coordinator.selectedOrderID == environment.secondOrderID)
        #expect(coordinator.path.count == 1)
        #expect(environment.stores.orderDetail.closeCounts == [1, 0])
    }

    /// 驗證系統返回清單時關閉詳情的 Store 一次
    @Test("返回清單時關閉詳情一次")
    func selectOrder_返回清單_關閉詳情一次() {
        // Given
        coordinator.selectOrder(environment.firstOrderID)

        // When
        coordinator.selectOrder(nil)
        coordinator.popToRoot()

        // Then
        #expect(coordinator.path.isEmpty)
        #expect(environment.stores.orderDetail.closeCounts == [1])
    }

    /// 驗證返回之後再開啟同一筆訂單，會建立新的 Store
    @Test("返回後再開啟同一筆時重新建立")
    func selectOrder_返回後再開啟_建立新的Store() {
        // Given
        coordinator.selectOrder(environment.firstOrderID)
        coordinator.selectOrder(nil)

        // When
        coordinator.selectOrder(environment.firstOrderID)

        // Then
        #expect(coordinator.selectedOrderID == environment.firstOrderID)
        #expect(environment.stores.orderDetail.closeCounts == [1, 0])
    }

    /// 驗證資料不能使用時不開啟詳情
    @Test("資料不能使用時不開啟詳情")
    func showDetail_沒有清單_不開啟() {
        // Given
        coordinator.close()

        // When
        coordinator.showDetail(of: environment.firstOrderID)

        // Then
        #expect(coordinator.path.isEmpty)
        #expect(environment.stores.orderDetail.requests.isEmpty)
    }

    /// 驗證詳情要前往其他畫面時，交給根 Coordinator 決定
    @Test("詳情的目的地交給根 Coordinator")
    func receive_詳情要前往其他畫面_交給根Coordinator() throws {
        // Given
        coordinator.selectOrder(environment.firstOrderID)
        let store = try #require(environment.stores.orderDetail.stores.last)
        store.outputsOnIntent = [.navigate(.orderMerge(primaryID: environment.firstOrderID))]

        // When
        coordinator.sendToDetail(OrderDetailIntent.MergeTapped.shared)

        // Then
        #expect(store.hasReceived([OrderDetailIntent.MergeTapped.shared]))
        #expect(environment.destinations == [.orderMerge(primaryID: environment.firstOrderID)])
    }

    // spectra-scenario: navigation-path-integrity / Filtering retains or clears the current order deterministically
    // spectra-scenario: navigation-path-integrity / Filtering retains or clears the current order deterministically / selection after a filter update
    /// 驗證篩選排除詳情的訂單時，等清單完成這次更新才收合
    @Test("篩選排除詳情的訂單時延後一個動作才收合")
    func receive_篩選排除詳情的訂單_延後才收合() async {
        // Given
        coordinator.selectOrder(environment.firstOrderID)
        environment.listStore.viewStateOnIntent = environment.listWithoutFirstOrder
        environment.listStore.outputsOnIntent = [.filtersChanged]

        // When
        coordinator.sendToList(OrderListIntent.SearchTextChanged(text: "不存在"))
        let selectedOrderID = coordinator.selectedOrderID
        await coordinator.pendingCollapse?.value

        // Then
        #expect(selectedOrderID == environment.firstOrderID)
        #expect(coordinator.path.isEmpty)
        #expect(environment.stores.orderDetail.closeCounts == [1])
    }

    /// 驗證等待期間篩選又改回來時，到期再檢查一次就不收合
    @Test("收合之前篩選又改回來時保留詳情")
    func receive_收合前篩選又改回來_保留詳情() async {
        // Given
        coordinator.selectOrder(environment.firstOrderID)
        environment.listStore.viewStateOnIntent = environment.listWithoutFirstOrder
        environment.listStore.outputsOnIntent = [.filtersChanged]
        coordinator.sendToList(OrderListIntent.SearchTextChanged(text: "不存在"))
        let first = coordinator.pendingCollapse

        // When
        environment.listStore.viewStateOnIntent = .sample
        coordinator.sendToList(OrderListIntent.SearchTextChanged(text: ""))
        await first?.value
        await coordinator.pendingCollapse?.value

        // Then
        #expect(coordinator.selectedOrderID == environment.firstOrderID)
        #expect(environment.stores.orderDetail.closeCounts == [0])
    }

    // spectra-scenario: navigation-path-integrity / Filtering retains or clears the current order deterministically
    /// 驗證篩選後仍列出詳情的訂單時保留詳情
    @Test("篩選後仍列出的訂單保留詳情")
    func receive_篩選後仍列出_保留詳情() async {
        // Given
        coordinator.selectOrder(environment.secondOrderID)
        environment.listStore.viewStateOnIntent = environment.listWithoutFirstOrder
        environment.listStore.outputsOnIntent = [.filtersChanged]

        // When
        coordinator.sendToList(OrderListIntent.SearchTextChanged(text: "還在"))
        await coordinator.pendingCollapse?.value

        // Then
        #expect(coordinator.selectedOrderID == environment.secondOrderID)
    }

    /// 驗證訂單改變後落在篩選之外、但篩選沒有改變時，正在看的詳情留著
    @Test("訂單改變到篩選外時保留詳情")
    func receive_篩選沒有改變而訂單不再列出_保留詳情() {
        // Given
        coordinator.selectOrder(environment.firstOrderID)
        environment.listStore.viewStateOnIntent = environment.listWithoutFirstOrder

        // When
        coordinator.sendToList(OrderListIntent.RetryRequested.shared)

        // Then
        #expect(coordinator.list?.host.viewState == environment.listWithoutFirstOrder)
        #expect(coordinator.pendingCollapse == nil)
        #expect(coordinator.selectedOrderID == environment.firstOrderID)
    }

    // spectra-scenario: navigation-path-integrity / Date context refresh clears an order excluded by a date filter
    /// 驗證跨日後只收合這次才被日期區間排除的訂單
    @Test("跨日後只收合這次才被排除的訂單")
    func receive_跨日後日期區間多排除訂單_只收合這次排除的() {
        // Given
        coordinator.selectOrder(environment.firstOrderID)

        // When
        coordinator.receive(
            .list(.ordersExcludedByDatePeriod(orderIDs: [environment.secondOrderID]))
        )
        let selectedOrderID = coordinator.selectedOrderID
        coordinator.receive(
            .list(.ordersExcludedByDatePeriod(orderIDs: [environment.firstOrderID]))
        )

        // Then
        #expect(selectedOrderID == environment.firstOrderID)
        #expect(coordinator.path.isEmpty)
    }

    // spectra-scenario: navigation-path-integrity / Customer navigation uses the existing search result
    /// 驗證只列出一位客戶的訂單時，仍列出的詳情保留，也不自動開啟詳情
    @Test("只列出一位客戶的訂單時保留仍列出的詳情")
    func showOrders_客戶的訂單仍包含詳情_保留詳情() {
        // Given
        coordinator.selectOrder(environment.firstOrderID)

        // When
        coordinator.showOrders(ofCustomer: "林書宇")

        // Then
        #expect(
            environment.listStore.hasReceived(
                [OrderListIntent.CustomerOrdersRequested(customerName: "林書宇")]
            )
        )
        #expect(coordinator.selectedOrderID == environment.firstOrderID)
        #expect(environment.stores.orderDetail.closeCounts == [0])
    }

    // spectra-scenario: navigation-path-integrity / Customer navigation uses the existing search result
    // spectra-scenario: navigation-path-integrity / Date context refresh clears an order excluded by a date filter
    /// 驗證只列出一個類別的訂單時，沒有列出的詳情立刻收合，不等下一個動作
    @Test("只列出一個類別的訂單時立刻收合沒有列出的詳情")
    func showOrders_類別的訂單不包含詳情_立刻收合() {
        // Given
        coordinator.selectOrder(environment.firstOrderID)
        environment.listStore.viewStateOnIntent = environment.listWithoutFirstOrder
        environment.listStore.outputsOnIntent = [.filtersChanged]

        // When
        coordinator.showOrders(ofCategory: "美妝")

        // Then
        #expect(
            environment.listStore.hasReceived(
                [OrderListIntent.CategoryOrdersRequested(categoryName: "美妝")]
            )
        )
        #expect(coordinator.path.isEmpty)
        #expect(coordinator.pendingCollapse == nil)
    }

    /// 驗證清單還沒依最新的訂單整理好時保留詳情，整理好之後才收合沒有列出的詳情
    @Test("清單還沒整理好時，等整理好才收合沒有列出的詳情")
    func showOrders_清單還沒整理好_整理好之後才收合() async {
        // Given
        coordinator.selectOrder(environment.firstOrderID)
        environment.listStore.viewStateOnIntent = .makeSample(isFilterResultPending: true)

        // When
        coordinator.showOrders(ofCategory: "美妝")
        let selectedOrderID = coordinator.selectedOrderID
        finishFiltering(with: environment.listWithoutFirstOrder)
        await coordinator.pendingCollapse?.value

        // Then
        #expect(selectedOrderID == environment.firstOrderID)
        #expect(coordinator.path.isEmpty)
    }

    // spectra-scenario: shared-presentation-store / The orders of a customer are opened after a change
    /// 驗證清單依最新的訂單整理好之後仍列出詳情的訂單時，詳情保持開啟
    @Test("清單整理好之後仍列出的訂單保留詳情")
    func showOrders_整理好之後仍列出_保留詳情() async {
        // Given
        coordinator.selectOrder(environment.secondOrderID)
        environment.listStore.viewStateOnIntent = .makeSample(isFilterResultPending: true)

        // When
        coordinator.showOrders(ofCustomer: "林書宇")
        finishFiltering(with: environment.listWithoutFirstOrder)
        await coordinator.pendingCollapse?.value

        // Then
        #expect(coordinator.selectedOrderID == environment.secondOrderID)
        #expect(environment.stores.orderDetail.closeCounts == [0])
    }

    /// 驗證沒有開啟詳情時，只列出客戶的訂單不會開啟詳情
    @Test("只列出一位客戶的訂單時不自動開啟詳情")
    func showOrders_沒有開啟詳情_不自動開啟() {
        // When
        coordinator.showOrders(ofCustomer: "林書宇")

        // Then
        #expect(coordinator.path.isEmpty)
        #expect(environment.stores.orderDetail.requests.isEmpty)
    }

    // spectra-scenario: destructive-action-safeguard / Successful deletion removes the item
    /// 驗證訂單在別處移除時關閉它的詳情
    @Test("訂單移除時關閉它的詳情")
    func receive_詳情的訂單移除_關閉詳情() {
        // Given
        coordinator.selectOrder(environment.firstOrderID)

        // When
        coordinator.receive(.list(.orderRemoved(orderID: environment.firstOrderID)))

        // Then
        #expect(coordinator.path.isEmpty)
        #expect(environment.stores.orderDetail.closeCounts == [1])
    }

    /// 驗證移除其他訂單時，目前的詳情不動
    @Test("移除其他訂單時保留目前的詳情")
    func receive_其他訂單移除_保留詳情() {
        // Given
        coordinator.selectOrder(environment.firstOrderID)

        // When
        coordinator.receive(.list(.orderRemoved(orderID: environment.secondOrderID)))

        // Then
        #expect(coordinator.selectedOrderID == environment.firstOrderID)
        #expect(environment.stores.orderDetail.closeCounts == [0])
    }

    /// 驗證詳情要求關閉時回到清單，它關閉前留下的說明之後才告知
    @Test("詳情要求關閉時回到清單並留下說明")
    func receive_詳情說明原因後要求關閉_回到清單並留下說明() throws {
        // Given
        coordinator.selectOrder(environment.firstOrderID)
        let store = try #require(environment.stores.orderDetail.stores.last)
        store.outputsOnIntent = [.noticeRaised(.removedElsewhere), .closeRequested]

        // When
        coordinator.sendToDetail(OrderDetailIntent.RetryRequested.shared)

        // Then
        #expect(coordinator.path.isEmpty)
        #expect(coordinator.closedDetailNotice == .removedElsewhere)
        #expect(store.closeCount == 1)
    }

    /// 驗證已經換成另一筆詳情後，舊詳情晚到的關閉要求不影響新的
    @Test("舊詳情晚到的關閉要求不影響目前的詳情")
    func receive_舊詳情晚到的關閉要求_不影響目前的詳情() throws {
        // Given
        coordinator.selectOrder(environment.firstOrderID)
        let previousHandle = try #require(environment.stores.orderDetail.stores.first).handle
        coordinator.selectOrder(environment.secondOrderID)

        // When
        coordinator.receive(.detail(.closeRequested, from: previousHandle.id))

        // Then
        #expect(coordinator.selectedOrderID == environment.secondOrderID)
    }

    /// 驗證離開詳情前還沒取走的輸出仍處理一次
    @Test("返回清單前還沒取走的輸出仍處理一次")
    func popToRoot_詳情有等待中的輸出_處理一次() throws {
        // Given
        coordinator.selectOrder(environment.firstOrderID)
        let store = try #require(environment.stores.orderDetail.stores.last)
        store.emit(.navigate(.campaignDetail(campaignID: "C1")))

        // When
        coordinator.popToRoot()

        // Then
        #expect(environment.destinations == [.campaignDetail(campaignID: "C1")])
        #expect(store.closeCount == 1)
    }
}

// MARK: - Nested Types

private extension OrdersCoordinatorDetailTests {

    /// 清單收到的意圖
    typealias OrderListIntent = SharedPresentation.orderlist.OrderListIntent

    /// 詳情收到的意圖
    typealias OrderDetailIntent = SharedPresentation.orderdetail.OrderDetailIntent
}

// MARK: - Computed Properties

private extension OrdersCoordinatorDetailTests {

    /// 受測的 Coordinator
    var coordinator: OrdersCoordinator {
        environment.coordinator
    }
}

// MARK: - Private Method

private extension OrdersCoordinatorDetailTests {

    /// 模擬清單依最新的訂單整理好：輸出的通知比狀態的通知先到
    ///
    /// - Parameter viewState: 整理好的清單
    func finishFiltering(with viewState: OrderListViewState) {
        environment.listStore.show(viewState)
        environment.listStore.emit(.filtersChanged)
        environment.listStore.handle.deliverOutputs { coordinator.receive(.list($0)) }
    }
}
