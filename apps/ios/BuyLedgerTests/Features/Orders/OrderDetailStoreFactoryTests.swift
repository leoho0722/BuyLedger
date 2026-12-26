//
//  OrderDetailStoreFactoryTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerShared
import BuyLedgerSharedCoreModel
import BuyLedgerSharedPresentation
import Foundation
import Testing

@testable import BuyLedger

/// `OrderDetailStoreFactory` 的單元測試，涵蓋讀取、狀態變更、刪除、前往其他畫面，以及 Preview 的固定資料
///
/// - Note: 狀態或輸出沒有出現時以時間上限讓測試失敗
@MainActor
@Suite(.timeLimit(.minutes(1)))
struct OrderDetailStoreFactoryTests {

    // spectra-scenario: order-merge / Entry from the order detail page
    /// 驗證開啟時讀出訂單，編輯與合併都以輸出交給父層，不寫入訂單
    ///
    /// - Throws: 建立資料庫、讀寫資料或關閉資料庫失敗時丟出錯誤
    @Test("編輯與合併都以輸出交給父層")
    func send_編輯與合併_交出目的地而且不寫入訂單() async throws {
        try await SharedLedgerTestSupport.withLedger { @MainActor environment in
            // Given
            let service = makeOrderService(environment)
            try await service.createOrder(makeOrder())
            let ordersBefore = try await service.fetchOrders()
            let handle = OrderDetailStoreFactory.live(environment: environment.object).make("O1")
            let initial = handle.host.viewState
            await handle.host.waitUntil { $0.loadedContent != nil }

            // When
            handle.host.send(Intent.EditTapped.shared)
            handle.host.send(Intent.MergeTapped.shared)

            // Then
            let ordersAfter = try await service.fetchOrders()
            let content = handle.host.viewState.loadedContent
            #expect(initial == .makeSample())
            #expect(content?.customerName == "陳美惠")
            #expect(content?.status == .confirmed)
            #expect(content?.financials.revenue == 4_980)
            #expect(content?.canMerge == true)
            let seed = SharedPresentation.orderedit.OrderEditSeed.Existing(orderId: "O1")
            #expect(
                handle.host.takeOutputs() == [
                    .navigate(.orderForm(OrderFormSeed(seed))),
                    .navigate(.orderMerge(primaryID: "O1")),
                ]
            )
            #expect(ordersAfter == ordersBefore)
            #expect(handle.close().isEmpty)
        }
    }

    /// 驗證選擇新狀態後寫入資料庫，詳情改為新的狀態，不需要重新開啟
    ///
    /// - Throws: 建立資料庫、讀寫資料或關閉資料庫失敗時丟出錯誤
    @Test("選擇新狀態後寫入資料庫並更新詳情")
    func send_選擇新狀態_寫入並更新詳情() async throws {
        try await SharedLedgerTestSupport.withLedger { @MainActor environment in
            // Given
            let service = makeOrderService(environment)
            try await service.createOrder(makeOrder())
            let handle = OrderDetailStoreFactory.live(environment: environment.object).make("O1")
            await handle.host.waitUntil { $0.loadedContent != nil }

            // When
            handle.host.send(Intent.StatusSelected(status: .ARRIVED))
            let isSavingAfterTap = handle.host.viewState.isSaving
            await handle.host.waitUntil { $0.loadedContent?.status == .arrived && !$0.isSaving }

            // Then
            let orders = try await service.fetchOrders()
            #expect(isSavingAfterTap)
            #expect(orders.map(\.status) == [.arrived])
            #expect(handle.host.viewState.notice == nil)
            #expect(handle.close().isEmpty)
        }
    }

    /// 驗證選擇已合併時拒絕並告知使用者，不寫入訂單
    ///
    /// - Throws: 建立資料庫、讀寫資料或關閉資料庫失敗時丟出錯誤
    @Test("選擇已合併時拒絕並告知使用者")
    func send_選擇已合併_告知使用者而且不寫入() async throws {
        try await SharedLedgerTestSupport.withLedger { @MainActor environment in
            // Given
            let service = makeOrderService(environment)
            try await service.createOrder(makeOrder())
            let handle = OrderDetailStoreFactory.live(environment: environment.object).make("O1")
            await handle.host.waitUntil { $0.loadedContent != nil }

            // When
            handle.host.send(Intent.StatusSelected(status: .MERGED))
            let notice = handle.host.viewState.notice
            handle.host.send(Intent.NoticeDismissed.shared)

            // Then
            let orders = try await service.fetchOrders()
            #expect(notice == .mergedStatusRejected)
            #expect(handle.host.viewState.notice == nil)
            #expect(orders.map(\.status) == [.confirmed])
            #expect(handle.close().isEmpty)
        }
    }

    /// 驗證確認刪除後訂單由資料庫移除，詳情交出一次關閉的要求；放棄時不刪除
    ///
    /// - Throws: 建立資料庫、讀寫資料或關閉資料庫失敗時丟出錯誤
    @Test("確認刪除後移除訂單並要求關閉，放棄時不刪除")
    func send_確認刪除_移除訂單並要求關閉() async throws {
        try await SharedLedgerTestSupport.withLedger { @MainActor environment in
            // Given
            let service = makeOrderService(environment)
            try await service.createOrder(makeOrder())
            let handle = OrderDetailStoreFactory.live(environment: environment.object).make("O1")
            await handle.host.waitUntil { $0.loadedContent != nil }

            // When
            handle.host.send(Intent.DeleteTapped.shared)
            handle.host.send(Intent.DeletionDismissed.shared)
            let isConfirmingAfterDismissal = handle.host.viewState.isConfirmingDeletion
            let ordersAfterDismissal = try await service.fetchOrders()
            handle.host.send(Intent.DeleteTapped.shared)
            let isConfirming = handle.host.viewState.isConfirmingDeletion
            handle.host.send(Intent.DeletionConfirmed.shared)
            let outputs = await handle.host.waitForOutputs()

            // Then
            let orders = try await service.fetchOrders()
            #expect(!isConfirmingAfterDismissal)
            #expect(ordersAfterDismissal.map(\.id) == ["O1"])
            #expect(isConfirming)
            #expect(outputs == [.closeRequested])
            #expect(orders.isEmpty)
            #expect(handle.close().isEmpty)
        }
    }

    /// 驗證訂單在別的畫面刪除時，詳情交出一次關閉的要求
    ///
    /// - Throws: 建立資料庫、讀寫資料或關閉資料庫失敗時丟出錯誤
    @Test("訂單在別處刪除時交出關閉的要求")
    func make_訂單在別處刪除_交出關閉的要求() async throws {
        try await SharedLedgerTestSupport.withLedger { @MainActor environment in
            // Given
            let service = makeOrderService(environment)
            try await service.createOrder(makeOrder())
            let handle = OrderDetailStoreFactory.live(environment: environment.object).make("O1")
            await handle.host.waitUntil { $0.loadedContent != nil }

            // When
            try await service.removeOrder("O1")
            let outputs = await handle.host.waitForOutputs()

            // Then
            #expect(outputs == [.closeRequested])
            #expect(handle.close().isEmpty)
        }
    }

    /// 驗證 Preview 的 handle 顯示固定內容，送出意圖沒有輸出
    @Test("Preview 的 handle 顯示固定內容")
    func previewValue_固定資料_送出意圖沒有輸出() {
        // Given
        let handle = OrderDetailStoreFactory.previewValue.make("O1")

        // When
        handle.host.send(Intent.EditTapped.shared)

        // Then
        #expect(handle.host.viewState == .sample)
        #expect(handle.close().isEmpty)
    }
}

// MARK: - Nested Types

private extension OrderDetailStoreFactoryTests {

    /// 送給共用 Store 的意圖
    typealias Intent = SharedPresentation.orderdetail.OrderDetailIntent
}

// MARK: - Private Method

private extension OrderDetailStoreFactoryTests {

    /// 建立已確認、客戶實付 4,980 的訂單 `O1`
    ///
    /// - Returns: 寫入資料庫的訂單
    func makeOrder() -> LedgerOrder {
        .fixture(
            id: "O1",
            customer: LedgerCustomer(name: "陳美惠", initials: "MH", tier: .regular),
            status: .confirmed,
            chargedAmount: 4_980
        )
    }

    /// 建立讀寫同一個共用資料庫的訂單 Service
    ///
    /// - Parameter environment: 共用物件
    /// - Returns: 訂單 Service
    func makeOrderService(_ environment: KotlinReference<SharedEnvironment>) -> OrderService {
        SharedOrderTestAccess(environment: environment, makeUUID: { UUID() }).service
    }
}
