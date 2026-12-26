//
//  OrderListStoreFactoryTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerShared
import BuyLedgerSharedCoreModel
import BuyLedgerSharedPresentation
import Foundation
import SwiftUI
import Testing

@testable import BuyLedger

/// `OrderListStoreFactory` 的單元測試，涵蓋讀取、導覽、搜尋、狀態變更與刪除，以及 Preview 的固定資料
///
/// - Note: 狀態或輸出沒有出現時以時間上限讓測試失敗
@MainActor
@Suite(.timeLimit(.minutes(1)))
struct OrderListStoreFactoryTests {

    /// 驗證正式工廠建立的 handle 一開始是載入中，不顯示空清單的其他內容
    ///
    /// - Throws: 建立或關閉資料庫失敗時丟出錯誤
    @Test("正式工廠建立的 handle 一開始是載入中")
    func make_共用資料庫_初始狀態是載入中() async throws {
        try await SharedLedgerTestSupport.withLedger { @MainActor environment in
            // Given
            let factory = OrderListStoreFactory.live(environment: environment.object)

            // When
            let handle = factory.make()

            // Then
            let viewState = handle.host.viewState
            #expect(viewState.loadState == .loading)
            #expect(viewState.sections.isEmpty)
            #expect(viewState.timeZone == nil)
            #expect(!viewState.isPresentingModal)
            #expect(handle.close().isEmpty)
        }
    }

    /// 驗證新增、編輯與合併都以輸出交給父層，不能合併的訂單沒有輸出
    ///
    /// - Throws: 建立資料庫、寫入資料或關閉資料庫失敗時丟出錯誤
    @Test("新增、編輯與合併都以輸出交給父層")
    func send_新增編輯與合併_交出目的地() async throws {
        // Given
        let orders = [
            LedgerOrder.fixture(id: "O1", status: .confirmed),
            LedgerOrder.fixture(id: "O2", status: .merged),
        ]
        try await OrderListStoreTestSupport.withLoadedList(orders: orders) { handle, _ in
            // When
            handle.host.send(OrderListIntent.NewOrderTapped.shared)
            handle.host.send(OrderListIntent.EditOrderTapped(orderId: "O1"))
            handle.host.send(OrderListIntent.MergeOrderTapped(orderId: "O1"))
            handle.host.send(OrderListIntent.MergeOrderTapped(orderId: "O2"))

            // Then
            #expect(
                handle.host.takeOutputs() == [
                    .navigate(
                        .orderForm(OrderFormSeed(OrderEditSeed.New(campaignName: nil)))
                    ),
                    .navigate(
                        .orderForm(OrderFormSeed(OrderEditSeed.Existing(orderId: "O1")))
                    ),
                    .navigate(.orderMerge(primaryID: "O1")),
                ]
            )
        }
    }

    /// 驗證搜尋框的綁定立即讀回輸入的文字，清單同時更新；文字沒有改變時不再通知父層
    ///
    /// - Throws: 建立資料庫、寫入資料或關閉資料庫失敗時丟出錯誤
    @Test("搜尋時立即讀回文字，每次改變通知父層一次")
    func binding_輸入搜尋文字_立即讀回並通知父層() async throws {
        // Given
        let orders = [LedgerOrder.fixture(id: "KEEP"), LedgerOrder.fixture(id: "HIDE")]
        try await OrderListStoreTestSupport.withLoadedList(orders: orders) { handle, _ in
            let searchText = handle.host.binding(
                { $0.searchText },
                send: { OrderListIntent.SearchTextChanged(text: $0) }
            )

            // When
            searchText.wrappedValue = "keep"
            let text = searchText.wrappedValue
            searchText.wrappedValue = "keep"

            // Then
            #expect(text == "keep")
            #expect(handle.host.viewState.items.map(\.id) == ["KEEP"])
            #expect(handle.host.takeOutputs() == [.filtersChanged])
        }
    }

    /// 驗證父層要求只看一位客戶的訂單時，搜尋文字換成客戶姓名並通知父層
    ///
    /// - Throws: 建立資料庫、寫入資料或關閉資料庫失敗時丟出錯誤
    @Test("父層要求只看一位客戶的訂單")
    func send_要求客戶的訂單_換成客戶姓名並通知父層() async throws {
        // Given
        let orders = [
            LedgerOrder.fixture(
                id: "O1",
                customer: LedgerCustomer(name: "陳美惠", initials: "MH", tier: .regular)
            ),
            LedgerOrder.fixture(id: "O2"),
        ]
        try await OrderListStoreTestSupport.withLoadedList(orders: orders) { handle, _ in
            // When
            handle.host.send(OrderListIntent.CustomerOrdersRequested(customerName: "陳美惠"))

            // Then
            #expect(handle.host.viewState.searchText == "陳美惠")
            #expect(handle.host.viewState.items.map(\.id) == ["O1"])
            #expect(handle.host.takeOutputs() == [.filtersChanged])
        }
    }

    // spectra-scenario: order-write-ordering / Successful write updates the list
    /// 驗證改一筆訂單的狀態後寫入資料庫，清單顯示新的狀態
    ///
    /// - Throws: 建立資料庫、讀寫資料或關閉資料庫失敗時丟出錯誤
    @Test("改一筆訂單的狀態後寫入資料庫並更新清單")
    func send_改一筆狀態_寫入並更新清單() async throws {
        // Given
        let order = LedgerOrder.fixture(id: "O1", status: .confirmed)
        try await OrderListStoreTestSupport.withLoadedList(orders: [order]) { handle, service in
            // When
            handle.host.send(OrderListIntent.StatusChangeRequested(orderId: "O1", status: .ARRIVED))
            await handle.host.waitUntil { statuses(in: $0) == [.arrived] }

            // Then
            let stored = try await service.fetchOrders()
            #expect(stored.map(\.status) == [.arrived])
            #expect(handle.host.viewState.notice == nil)
            #expect(handle.host.takeOutputs().isEmpty)
        }
    }

    // spectra-scenario: order-batch-status-update / Apply target status to multiple orders
    /// 驗證批次改狀態只改勾選的訂單，並離開多選模式
    ///
    /// - Throws: 建立資料庫、讀寫資料或關閉資料庫失敗時丟出錯誤
    @Test("批次改狀態只改勾選的訂單並離開多選模式")
    func send_批次改狀態_只改勾選的訂單() async throws {
        // Given
        let orders = ["A", "B", "C"].map { LedgerOrder.fixture(id: $0, status: .confirmed) }
        try await OrderListStoreTestSupport.withLoadedList(orders: orders) { handle, service in
            handle.host.send(OrderListIntent.SelectionModeToggled.shared)
            handle.host.send(OrderListIntent.OrderSelectionToggled(orderId: "A"))
            handle.host.send(OrderListIntent.OrderSelectionToggled(orderId: "C"))

            // When
            handle.host.send(OrderListIntent.BatchStatusPicked(status: .SHIPPING))
            await handle.host.waitUntil { statuses(in: $0) == [.shipping, .confirmed, .shipping] }

            // Then
            let stored = try await service.fetchOrders()
            #expect(stored.map(\.id) == ["A", "B", "C"])
            #expect(stored.map(\.status) == [.shipping, .confirmed, .shipping])
            #expect(!handle.host.viewState.isSelecting)
            #expect(handle.host.viewState.selectedOrderIDs.isEmpty)
        }
    }

    /// 驗證確認刪除後訂單由資料庫移除，並交出一次訂單已經不存在的輸出
    ///
    /// - Throws: 建立資料庫、讀寫資料或關閉資料庫失敗時丟出錯誤
    @Test("確認刪除後移除訂單並通知父層")
    func send_確認刪除_移除訂單並通知父層() async throws {
        // Given
        let orders = [LedgerOrder.fixture(id: "O1"), LedgerOrder.fixture(id: "O2")]
        try await OrderListStoreTestSupport.withLoadedList(orders: orders) { handle, service in
            // When
            handle.host.send(OrderListIntent.DeleteOrderTapped(orderId: "O1"))
            handle.host.send(OrderListIntent.DeleteConfirmed.shared)
            let outputs = await handle.host.waitForOutputs()

            // Then
            let stored = try await service.fetchOrders()
            #expect(outputs == [.orderRemoved(orderID: "O1")])
            #expect(stored.map(\.id) == ["O2"])
            #expect(handle.host.viewState.deleteConfirmation == nil)
        }
    }

    /// 驗證從 AI 摘要的提示前往設定時交出輸出
    ///
    /// - Throws: 建立資料庫、寫入資料或關閉資料庫失敗時丟出錯誤
    @Test("從 AI 摘要的提示前往設定")
    func send_前往AI設定_交出輸出() async throws {
        // Given
        try await OrderListStoreTestSupport.withLoadedList(orders: []) { handle, _ in
            // When
            handle.host.send(OrderListIntent.AiSettingsTapped.shared)

            // Then
            #expect(handle.host.takeOutputs() == [.navigate(.settings)])
        }
    }

    /// 驗證 Preview 的 handle 顯示固定清單，送出意圖沒有輸出
    @Test("Preview 的 handle 顯示固定清單而且沒有輸出")
    func previewValue_固定資料_送出意圖沒有輸出() {
        // Given
        let handle = OrderListStoreFactory.previewValue.make()

        // When
        handle.host.send(OrderListIntent.NewOrderTapped.shared)

        // Then
        #expect(handle.host.viewState == .sample)
        #expect(handle.close().isEmpty)
    }
}

// MARK: - Nested Types

private extension OrderListStoreFactoryTests {

    /// 送給共用 Store 的意圖
    typealias OrderListIntent = SharedPresentation.orderlist.OrderListIntent

    /// 開啟訂單表單的方式
    typealias OrderEditSeed = SharedPresentation.orderedit.OrderEditSeed
}

// MARK: - Private Method

private extension OrderListStoreFactoryTests {

    /// 取出清單每一列顯示的訂單狀態
    ///
    /// - Parameter viewState: 清單的值
    /// - Returns: 依清單順序的狀態
    func statuses(in viewState: OrderListViewState) -> [OrderStatus] {
        viewState.items.compactMap { item in
            guard case .statusAndProfit(let status, _, _) = item.content.trailing else {
                return nil
            }
            return status
        }
    }
}
