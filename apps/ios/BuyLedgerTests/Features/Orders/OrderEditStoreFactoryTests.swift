//
//  OrderEditStoreFactoryTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerShared
import BuyLedgerSharedPresentation
import Foundation
import Testing

@testable import BuyLedger

/// `OrderEditStoreFactory` 的單元測試，涵蓋新增、編輯、合併確認、捨棄、寫入失敗，以及 Preview 的固定資料
///
/// - Note: 狀態或輸出沒有出現時以時間上限讓測試失敗
@MainActor
@Suite(.timeLimit(.minutes(1)))
struct OrderEditStoreFactoryTests {

    /// 驗證填好必填欄位後才可以儲存，寫入完成後交出新訂單的編號，預先選好的開團一併存檔
    ///
    /// - Throws: 建立資料庫、讀取訂單或關閉資料庫失敗時丟出錯誤，沒有新增訂單時由 `#require` 丟出
    @Test("新增訂單儲存後交出新訂單的編號")
    func send_填好必填欄位後儲存_寫入並交出新增() async throws {
        try await SharedLedgerTestSupport.withLedger { @MainActor environment in
            // Given
            let seed = OrderEditSeed.New(campaignName: "四月韓國團")
            let handle = await OrderEditStoreTestSupport.openForm(seed, in: environment)
            let opened = handle.host.viewState
            OrderEditStoreTestSupport.fillRequiredFields(of: handle.host)
            let filled = handle.host.viewState

            // When
            handle.host.send(Intent.SaveTapped.shared)
            let saving = handle.host.viewState
            let outputs = await handle.host.waitForOutputs()

            // Then
            let orders = try await OrderEditStoreTestSupport.makeOrderService(environment)
                .fetchOrders()
            let order = try #require(orders.first)
            #expect(opened.isNewOrder)
            #expect(!opened.canSave)
            #expect(opened.editor?.form.campaignNames == ["四月韓國團"])
            #expect(opened.editor?.form.date == Date(timeIntervalSince1970: 1_700_000_000))
            #expect(filled.canSave)
            #expect(saving.phase == .saving)
            #expect(outputs == [.orderCreated(orderID: order.id)])
            #expect(orders.count == 1)
            #expect(order.customer.name == "陳美惠")
            #expect(order.orderSource == "IG")
            #expect(order.categories == ["美妝"])
            #expect(order.campaignNames == ["四月韓國團"])
            #expect(handle.close().isEmpty)
        }
    }

    /// 驗證編輯既有訂單儲存後只改使用者改過的欄位，交出更新的輸出
    ///
    /// - Throws: 建立資料庫、讀寫訂單或關閉資料庫失敗時丟出錯誤
    @Test("編輯訂單儲存後交出更新")
    func send_編輯既有訂單後儲存_寫入並交出更新() async throws {
        try await SharedLedgerTestSupport.withLedger { @MainActor environment in
            // Given
            let service = OrderEditStoreTestSupport.makeOrderService(environment)
            try await service.createOrder(OrderEditStoreTestSupport.makeOrder())
            let seed = OrderEditSeed.Existing(orderId: "A0001")
            let handle = await OrderEditStoreTestSupport.openForm(seed, in: environment)
            let opened = handle.host.viewState

            // When
            handle.host.send(Intent.NotesChanged(notes: "新的備註"))
            let isDirty = handle.host.viewState.editor?.flags.isDirty
            handle.host.send(Intent.SaveTapped.shared)
            let outputs = await handle.host.waitForOutputs()

            // Then
            let orders = try await service.fetchOrders()
            #expect(!opened.isNewOrder)
            #expect(opened.editor?.flags.isDirty == false)
            #expect(isDirty == true)
            #expect(outputs == [.orderUpdated(orderID: "A0001")])
            #expect(orders == [OrderEditStoreTestSupport.makeOrder(notes: "新的備註")])
            #expect(handle.close().isEmpty)
        }
    }

    /// 驗證合併確認帶入兩筆訂單合併後的內容，儲存後來源改為已合併，並交出新訂單與兩筆來源的編號
    ///
    /// - Throws: 建立資料庫、讀寫訂單或關閉資料庫失敗時丟出錯誤，沒有合併後的訂單時由 `#require` 丟出
    @Test("合併確認儲存後交出合併的結果")
    func send_合併確認後儲存_寫入並交出合併() async throws {
        try await SharedLedgerTestSupport.withLedger { @MainActor environment in
            // Given
            let service = OrderEditStoreTestSupport.makeOrderService(environment)
            let primary = OrderEditStoreTestSupport.makeOrder(chargedAmount: 1_000)
            let secondary = LedgerOrder.fixture(
                id: "A0002",
                customer: primary.customer,
                chargedAmount: 500,
                orderSource: "IG",
                categories: ["服飾"]
            )
            try await service.upsertOrders([primary, secondary])
            let seed = OrderEditSeed.Merge(
                primaryId: "A0001",
                secondaryId: "A0002",
                keptPhotoHashes: []
            )
            let handle = await OrderEditStoreTestSupport.openForm(seed, in: environment)
            let opened = handle.host.viewState

            // When
            handle.host.send(Intent.SaveTapped.shared)
            let outputs = await handle.host.waitForOutputs()

            // Then
            let orders = try await service.fetchOrders()
            let merged = try #require(orders.first { !["A0001", "A0002"].contains($0.id) })
            #expect(opened.isNewOrder)
            #expect(opened.editor?.flags.isMergeContext == true)
            #expect(opened.editor?.form.chargedAmount == 1_500)
            #expect(opened.editor?.form.categories == ["美妝", "服飾"])
            #expect(
                outputs == [.ordersMerged(orderID: merged.id, sourceIDs: ["A0001", "A0002"])]
            )
            #expect(merged.mergedSourceIDs == ["A0001", "A0002"])
            #expect(orders.count == 3)
            #expect(orders.count(where: { $0.status == .merged }) == 2)
            #expect(handle.close().isEmpty)
        }
    }

    /// 驗證有修改時取消會先詢問，放棄捨棄時留在表單，確認後才交出關閉
    ///
    /// - Throws: 建立或關閉資料庫失敗時丟出錯誤
    @Test("有修改時取消先詢問，確認捨棄後交出關閉")
    func send_有修改時取消_先詢問再關閉() async throws {
        try await SharedLedgerTestSupport.withLedger { @MainActor environment in
            // Given
            let seed = OrderEditSeed.New(campaignName: nil)
            let handle = await OrderEditStoreTestSupport.openForm(seed, in: environment)
            handle.host.send(Intent.CustomerNameChanged(name: "陳美惠"))

            // When
            handle.host.send(Intent.CancelTapped.shared)
            let asking = handle.host.viewState
            handle.host.send(Intent.DiscardDismissed.shared)
            let kept = handle.host.viewState
            let outputsWhileKept = handle.host.takeOutputs()
            handle.host.send(Intent.CancelTapped.shared)
            handle.host.send(Intent.DiscardConfirmed.shared)

            // Then
            #expect(asking.isDiscardConfirmationPresented)
            #expect(asking.isDismissDisabled)
            #expect(!kept.isDiscardConfirmationPresented)
            #expect(kept.editor?.form.customerName == "陳美惠")
            #expect(outputsWhileKept == [])
            #expect(handle.host.viewState.phase == .closed)
            #expect(handle.host.takeOutputs() == [.closed])
            #expect(handle.close().isEmpty)
        }
    }

    /// 驗證寫入失敗時表單留在畫面上並說明原因，輸入都還在，看過說明後可以再儲存
    ///
    /// - Throws: 建立或關閉資料庫失敗時丟出錯誤
    /// - Note: 還沒接上寫回掛勾時，共用資料庫的寫入都會失敗
    @Test("寫入失敗時說明原因並保留輸入")
    func send_寫入失敗_說明原因並保留輸入() async throws {
        try await SharedLedgerTestSupport.withLedger(
            requiresWriteBack: true
        ) { @MainActor environment in
            // Given
            let seed = OrderEditSeed.New(campaignName: nil)
            let handle = await OrderEditStoreTestSupport.openForm(seed, in: environment)
            OrderEditStoreTestSupport.fillRequiredFields(of: handle.host)

            // When
            handle.host.send(Intent.SaveTapped.shared)
            await handle.host.waitUntil { $0.problem != nil }
            let failed = handle.host.viewState
            handle.host.send(Intent.ProblemDismissed.shared)

            // Then
            #expect(failed.phase == .editing)
            #expect(failed.problem == .saveFailed)
            #expect(failed.editor?.form.customerName == "陳美惠")
            #expect(handle.host.viewState.problem == nil)
            #expect(handle.host.viewState.canSave)
            #expect(handle.host.takeOutputs() == [])
            #expect(handle.close().isEmpty)
        }
    }

    /// 驗證要編輯的訂單已經不存在時說明原因，不顯示表單，只能關閉
    ///
    /// - Throws: 建立或關閉資料庫失敗時丟出錯誤
    @Test("要編輯的訂單不存在時只能關閉")
    func make_訂單不存在_只能關閉() async throws {
        try await SharedLedgerTestSupport.withLedger { @MainActor environment in
            // Given
            let handle = OrderEditStoreFactory.live(environment: environment.object).make(
                OrderEditSeed.Existing(orderId: "不存在")
            )

            // When
            await handle.host.waitUntil { $0.phase != .loading }
            let missing = handle.host.viewState
            handle.host.send(Intent.CancelTapped.shared)

            // Then
            #expect(missing.phase == .missing)
            #expect(missing.editor == nil)
            #expect(handle.host.takeOutputs() == [.closed])
            #expect(handle.close().isEmpty)
        }
    }

    /// 驗證 Preview 的 handle 顯示固定內容，送出意圖沒有輸出
    @Test("Preview 的 handle 顯示固定內容")
    func previewValue_固定資料_送出意圖沒有輸出() {
        // Given
        let handle = OrderEditStoreFactory.previewValue.make(OrderEditSeed.New(campaignName: nil))

        // When
        handle.host.send(Intent.CancelTapped.shared)

        // Then
        #expect(handle.host.viewState == .sample)
        #expect(handle.close().isEmpty)
    }
}

// MARK: - Nested Types

private extension OrderEditStoreFactoryTests {

    /// 送給共用 Store 的意圖
    typealias Intent = SharedPresentation.orderedit.OrderEditIntent

    /// 開啟表單的方式
    typealias OrderEditSeed = SharedPresentation.orderedit.OrderEditSeed
}
