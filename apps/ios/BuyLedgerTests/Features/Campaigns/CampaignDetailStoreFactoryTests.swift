//
//  CampaignDetailStoreFactoryTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerShared
import BuyLedgerSharedPresentation
import Foundation
import Testing

@testable import BuyLedger

/// `CampaignDetailStoreFactory` 的單元測試，涵蓋初始的篩選、收款切換、在別處刪除時關閉，以及 Preview 的固定資料
///
/// - Note: 狀態或輸出沒有出現時以時間上限讓測試失敗
@MainActor
@Suite(.timeLimit(.minutes(1)))
struct CampaignDetailStoreFactoryTests {

    /// 驗證詳情沿用傳入的只看未收款，關閉後列出全部客戶並交出新的設定
    ///
    /// - Throws: 建立資料庫、寫入資料或關閉資料庫失敗時丟出錯誤
    @Test("詳情沿用傳入的只看未收款，切換時交出新的設定")
    func make_只看未收款_切換後列出全部客戶() async throws {
        try await SharedLedgerTestSupport.withLedger { @MainActor environment in
            // Given
            try await seed(environment)
            let handle = CampaignDetailStoreFactory(environment: environment).make(
                CampaignDetailStoreFactory.Request(campaignID: "C1", isShowingUnpaidOnly: true)
            )
            let initial = handle.host.viewState
            await handle.host.waitUntil { $0.content != .loading }
            let unpaidCustomers = customerNames(in: handle.host.viewState)

            // When
            handle.host.send(Intent.UnpaidOnlyToggled(isOn: false))
            let outputs = handle.host.takeOutputs()
            await handle.host.waitUntil { customerNames(in: $0).count == 2 }

            // Then
            #expect(initial == .makeSample(campaignID: "C1", isShowingUnpaidOnly: true))
            #expect(unpaidCustomers == ["陳美惠"])
            #expect(outputs == [.unpaidOnlyChanged(false)])
            #expect(Set(customerNames(in: handle.host.viewState)) == ["陳美惠", "林書宇"])
            #expect(handle.close().isEmpty)
        }
    }

    /// 驗證點選收款狀態時只交出要寫入的狀態，編輯時交出表單的目的地，詳情自己不寫入訂單
    ///
    /// - Throws: 建立資料庫、讀寫資料或關閉資料庫失敗時丟出錯誤
    @Test("切換收款與編輯都以輸出交給父層")
    func send_切換收款與編輯_交出輸出而且不寫入訂單() async throws {
        try await SharedLedgerTestSupport.withLedger { @MainActor environment in
            // Given
            try await seed(environment)
            let handle = CampaignDetailStoreFactory(environment: environment).make(
                CampaignDetailStoreFactory.Request(campaignID: "C1", isShowingUnpaidOnly: false)
            )
            await handle.host.waitUntil { $0.content != .loading }
            let service = makeOrderService(environment)
            let ordersBefore = try await service.fetchOrders()

            // When
            handle.host.send(Intent.ReceiptToggleTapped(orderId: "PENDING"))
            handle.host.send(Intent.ReceiptToggleTapped(orderId: "RECEIVED"))
            handle.host.send(Intent.EditTapped.shared)

            // Then
            let ordersAfter = try await service.fetchOrders()
            #expect(
                handle.host.takeOutputs() == [
                    .receiptStatusToggleRequested(orderID: "PENDING", status: .received),
                    .receiptStatusToggleRequested(orderID: "RECEIVED", status: .pending),
                    .navigate(.campaignForm(campaignID: "C1")),
                ]
            )
            #expect(ordersAfter == ordersBefore)
            #expect(handle.close().isEmpty)
        }
    }

    /// 驗證開團在別的畫面刪除時，詳情交出一次關閉的要求
    ///
    /// - Throws: 建立資料庫、讀寫資料或關閉資料庫失敗時丟出錯誤
    @Test("開團在別處刪除時交出關閉的要求")
    func make_開團在別處刪除_交出關閉的要求() async throws {
        try await SharedLedgerTestSupport.withLedger { @MainActor environment in
            // Given
            try await seed(environment)
            let handle = CampaignDetailStoreFactory(environment: environment).make(
                CampaignDetailStoreFactory.Request(campaignID: "C1", isShowingUnpaidOnly: false)
            )
            await handle.host.waitUntil { $0.content != .loading }

            // When
            let service = SharedCampaignAdapter(environment: environment).service
            _ = try await service.removeCampaign("C1", "四月韓國團")
            let outputs = await handle.host.waitForOutputs()

            // Then
            #expect(outputs == [.closeRequested])
            #expect(handle.close().isEmpty)
        }
    }

    // spectra-scenario: campaign-management / Settle a closed campaign
    /// 驗證確認結團後資料庫記下結團日期而且狀態不變，詳情改為已結團，不需要重新開啟
    ///
    /// - Throws: 建立資料庫、讀寫資料或關閉資料庫失敗時丟出錯誤
    @Test("確認結團後詳情改為已結團")
    func send_確認結團_詳情改為已結團() async throws {
        try await SharedLedgerTestSupport.withLedger { @MainActor environment in
            // Given
            try await seed(environment)
            let handle = CampaignDetailStoreFactory(environment: environment).make(
                CampaignDetailStoreFactory.Request(campaignID: "C1", isShowingUnpaidOnly: false)
            )
            await handle.host.waitUntil { $0.content != .loading }

            // When
            handle.host.send(Intent.SettleTapped.shared)
            let confirmation = handle.host.viewState.confirmation
            handle.host.send(Intent.ConfirmationAccepted.shared)
            await handle.host.waitUntil { loadedContent(of: $0)?.isSettled == true }

            // Then
            let campaigns = try await SharedCampaignAdapter(environment: environment).service
                .fetchCampaigns()
            #expect(confirmation == .settlement(campaignName: "四月韓國團"))
            #expect(campaigns.map(\.settledDate) == [Date(timeIntervalSince1970: 1_700_000_000)])
            #expect(campaigns.map(\.status) == [.closed])
            #expect(handle.close().isEmpty)
        }
    }

    /// 驗證 Preview 的 handle 顯示固定內容，送出意圖沒有輸出
    @Test("Preview 的 handle 顯示固定內容")
    func previewValue_固定資料_送出意圖沒有輸出() {
        // Given
        let handle = CampaignDetailStoreFactory.previewValue.make(
            CampaignDetailStoreFactory.Request(campaignID: "C1", isShowingUnpaidOnly: false)
        )

        // When
        handle.host.send(Intent.EditTapped.shared)

        // Then
        #expect(handle.host.viewState == CampaignDetailViewState.sample)
        #expect(handle.close().isEmpty)
    }
}

// MARK: - Nested Types

private extension CampaignDetailStoreFactoryTests {

    /// 送給共用 Store 的意圖
    typealias Intent = SharedPresentation.campaigns.CampaignDetailIntent
}

// MARK: - Private Method

private extension CampaignDetailStoreFactoryTests {

    /// 寫入已收單的開團 `C1` 與兩位客戶的訂單，一筆待收款、一筆已收款
    ///
    /// - Parameter environment: 共用物件
    /// - Throws: 寫入失敗時丟出錯誤
    func seed(_ environment: KotlinReference<SharedEnvironment>) async throws {
        let campaigns = SharedCampaignAdapter(environment: environment).service
        try await campaigns.saveCampaign(
            .fixture(id: "C1", name: "四月韓國團", status: .closed)
        )
        let orders = makeOrderService(environment)
        try await orders.upsertOrder(
            .fixture(
                id: "PENDING",
                customer: LedgerCustomer(name: "陳美惠", initials: "陳", tier: .regular),
                campaignNames: ["四月韓國團"],
                paymentReceiptStatus: .pending
            )
        )
        try await orders.upsertOrder(
            .fixture(
                id: "RECEIVED",
                customer: LedgerCustomer(name: "林書宇", initials: "林", tier: .regular),
                campaignNames: ["四月韓國團"],
                paymentReceiptStatus: .received
            )
        )
    }

    /// 建立讀寫同一個共用資料庫的訂單 Service
    ///
    /// - Parameter environment: 共用物件
    /// - Returns: 訂單 Service
    func makeOrderService(_ environment: KotlinReference<SharedEnvironment>) -> OrderService {
        SharedOrderAdapter(environment: environment, makeUUID: { UUID() }).service
    }

    /// 取得已讀到的詳情內容
    ///
    /// - Parameter viewState: 詳情的畫面值
    /// - Returns: 已讀到的內容；還沒讀到時為 `nil`
    func loadedContent(of viewState: CampaignDetailViewState) -> CampaignDetailContent? {
        guard case .loaded(let content) = viewState.content else {
            return nil
        }
        return content
    }

    /// 取得分貨區目前列出的客戶
    ///
    /// - Parameter viewState: 詳情的畫面值
    /// - Returns: 依顯示順序的客戶名稱
    func customerNames(in viewState: CampaignDetailViewState) -> [String] {
        loadedContent(of: viewState)?.figures?.distribution.map(\.customerName) ?? []
    }
}
