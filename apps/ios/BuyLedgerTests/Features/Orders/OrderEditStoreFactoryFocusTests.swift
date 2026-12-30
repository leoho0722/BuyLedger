//
//  OrderEditStoreFactoryFocusTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerShared
import BuyLedgerSharedPresentation
import Foundation
import Testing

@testable import BuyLedger

/// 訂單表單由真的共用 Store 觸發的焦點測試，涵蓋開啟、選擇器、取消、儲存與輸入欄移除
///
/// - Note: 狀態或輸出沒有出現時以時間上限讓測試失敗
@MainActor
@Suite(.timeLimit(.hangLimit))
struct OrderEditStoreFactoryFocusTests {

    // spectra-scenario: text-input-ergonomics / New order focuses the first field
    /// 驗證新增訂單可以編輯時聚焦客戶名稱，選好訂單來源返回後不再聚焦
    ///
    /// - Throws: 建立或關閉資料庫失敗時丟出錯誤
    @Test("新增訂單聚焦客戶名稱，從選擇器返回後不重新聚焦")
    func send_新增訂單後從選擇器返回_只在開啟時聚焦() async throws {
        try await SharedTestLedger().withEnvironment { environment in
            // Given
            let seed = OrderEditSeed.New(campaignName: nil)

            // When
            let handle = await OrderEditTestLedger(environment: environment).openForm(seed)
            let focusAfterOpening = handle.host.focusedField
            handle.host.send(Intent.PickerOpened(picker: .ORDER_SOURCE))
            let focusWhilePicking = handle.host.focusedField
            handle.host.send(Intent.OrderSourceSelected(name: "IG"))
            let isPickerClosed = handle.host.viewState.presentedPicker == nil

            // Then
            #expect(focusAfterOpening == .customerName)
            #expect(focusWhilePicking == nil)
            #expect(isPickerClosed)
            #expect(handle.host.focusedField == nil)
            #expect(handle.close().isEmpty)
        }
    }

    // spectra-scenario: text-input-ergonomics / Focus does not persist across presentations
    /// 驗證編輯既有訂單時不自動聚焦，輸入備註時焦點不動
    ///
    /// - Throws: 建立資料庫、寫入訂單或關閉資料庫失敗時丟出錯誤
    @Test("編輯既有訂單不搶走焦點，輸入時焦點不動")
    func make_編輯既有訂單_不自動聚焦() async throws {
        try await SharedTestLedger().withEnvironment { environment in
            // Given
            try await OrderEditTestLedger(environment: environment).makeOrderAccess()
                .putOrder(OrderEditStoreTestSupport.makeOrder())
            let seed = OrderEditSeed.Existing(orderId: "A0001")

            // When
            let handle = await OrderEditTestLedger(environment: environment).openForm(seed)
            let focusAfterOpening = handle.host.focusedField
            handle.host.focusedField = .notes
            handle.host.send(Intent.NotesChanged(notes: "新"))
            handle.host.send(Intent.NotesChanged(notes: "新的備註"))

            // Then
            #expect(focusAfterOpening == nil)
            #expect(handle.host.focusedField == .notes)
            #expect(handle.close().isEmpty)
        }
    }

    // spectra-scenario: text-input-ergonomics / Focus does not persist across presentations
    /// 驗證沒有修改就取消時收起鍵盤並交出關閉
    ///
    /// - Throws: 建立或關閉資料庫失敗時丟出錯誤
    @Test("沒有修改就取消時收起鍵盤")
    func send_沒有修改就取消_清除焦點並交出關閉() async throws {
        try await SharedTestLedger().withEnvironment { environment in
            // Given
            let seed = OrderEditSeed.New(campaignName: nil)
            let handle = await OrderEditTestLedger(environment: environment).openForm(seed)
            let focusBeforeCancelling = handle.host.focusedField

            // When
            handle.host.send(Intent.CancelTapped.shared)

            // Then
            #expect(focusBeforeCancelling == .customerName)
            #expect(handle.host.focusedField == nil)
            #expect(handle.host.takeOutputs() == [.closeRequested])
            #expect(handle.close().isEmpty)
        }
    }

    /// 驗證按下儲存時立即收起鍵盤，寫入完成後交出新增的訂單
    ///
    /// - Throws: 建立資料庫、讀取訂單或關閉資料庫失敗時丟出錯誤，沒有新增訂單時由 `#require` 丟出
    @Test("按下儲存時收起鍵盤並寫入")
    func send_儲存_清除焦點並寫入() async throws {
        try await SharedTestLedger().withEnvironment { environment in
            // Given
            let seed = OrderEditSeed.New(campaignName: nil)
            let handle = await OrderEditTestLedger(environment: environment).openForm(seed)
            OrderEditStoreTestSupport.fillRequiredFields(of: handle.host)
            handle.host.focusedField = .customerName

            // When
            handle.host.send(Intent.SaveTapped.shared)
            let focusWhileSaving = handle.host.focusedField
            let outputs = await handle.host.waitForOutputs()

            // Then
            let orders = try await OrderEditTestLedger(environment: environment).makeOrderAccess()
                .fetchOrders()
            let order = try #require(orders.first)
            #expect(focusWhileSaving == nil)
            #expect(outputs == [.orderCreated(orderID: order.id)])
            #expect(handle.host.focusedField == nil)
            #expect(handle.close().isEmpty)
        }
    }

    /// 驗證刪除正在輸入的費用時收起鍵盤，刪除別的費用時焦點不動
    ///
    /// - Throws: 建立資料庫、寫入訂單或關閉資料庫失敗時丟出錯誤
    @Test("刪除正在輸入的費用時收起鍵盤")
    func send_刪除費用_只在輸入欄移除時清除焦點() async throws {
        try await SharedTestLedger().withEnvironment { environment in
            // Given
            let order = LedgerOrder.fixture(
                id: "A0001",
                categories: ["美妝"],
                feeEntries: [
                    .fixture(name: "平台手續費", value: .literal("0.05"), origin: .orderSource),
                    .fixture(name: "包材費", calculation: .fixedAmount, value: 30),
                ]
            )
            try await OrderEditTestLedger(environment: environment).makeOrderAccess(
                
            ).putOrder(order)
            let seed = OrderEditSeed.Existing(orderId: "A0001")
            let handle = await OrderEditTestLedger(environment: environment).openForm(seed)
            handle.host.focusedField = .feeValue(name: "平台手續費")

            // When
            handle.host.send(Intent.FeeDeleted(name: "包材費"))
            let focusAfterDeletingOther = handle.host.focusedField
            handle.host.send(Intent.FeeDeleted(name: "平台手續費"))

            // Then
            #expect(focusAfterDeletingOther == .feeValue(name: "平台手續費"))
            #expect(handle.host.focusedField == nil)
            #expect(handle.close().isEmpty)
        }
    }
}

// MARK: - Nested Types

private extension OrderEditStoreFactoryFocusTests {

    /// 送給共用 Store 的意圖
    typealias Intent = SharedPresentation.orderedit.OrderEditIntent

    /// 開啟表單的方式
    typealias OrderEditSeed = SharedPresentation.orderedit.OrderEditSeed
}
