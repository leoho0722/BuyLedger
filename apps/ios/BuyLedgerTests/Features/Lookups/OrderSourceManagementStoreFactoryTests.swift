//
//  OrderSourceManagementStoreFactoryTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerShared
import BuyLedgerSharedPresentation
import Foundation
import Observation
import Testing

@testable import BuyLedger

/// `OrderSourceManagementStoreFactory` 的單元測試，涵蓋建立的 handle、輸入時的焦點、關閉表單與 Preview 的固定資料
///
/// - Note: 編輯表單讀到主檔後才開啟，狀態沒有改變時以時間上限讓測試失敗
@MainActor
@Suite(.timeLimit(.minutes(1)))
struct OrderSourceManagementStoreFactoryTests {

    /// 驗證正式工廠建立的 handle 一開始還沒讀到主檔也沒有呈現，開啟新增表單後在同一次更新內出現
    ///
    /// - Throws: 建立或關閉資料庫失敗時丟出錯誤
    @Test("正式工廠建立的 handle 可以開啟新增表單")
    func make_共用資料庫_可以開啟新增表單() async throws {
        try await SharedLedgerTestSupport.withLedger { @MainActor environment in
            // Given
            let handle = OrderSourceManagementStoreFactory(environment: environment).make()
            let initial = handle.host.viewState

            // When
            handle.host.send(OrderSourceManagementIntent.AddButtonTapped.shared)

            // Then
            #expect(initial == .makeSample(hasLoaded: false))
            #expect(handle.host.viewState.form == .addition(.makeSample()))
            #expect(handle.host.viewState.isPresentingModal)
            #expect(handle.close().isEmpty)
        }
    }

    /// 驗證連續輸入名稱時宿主立即是新值，焦點留在名稱欄；取消時先詢問，確認後關閉並收起鍵盤
    ///
    /// - Throws: 建立或關閉資料庫失敗時丟出錯誤
    @Test("輸入名稱時焦點不動，確認捨棄後關閉並收起鍵盤")
    func send_輸入名稱後捨棄_關閉表單並收起鍵盤() async throws {
        try await SharedLedgerTestSupport.withLedger { @MainActor environment in
            // Given
            let handle = OrderSourceManagementStoreFactory(environment: environment).make()
            handle.host.send(OrderSourceManagementIntent.AddButtonTapped.shared)
            handle.host.focusedField = .name

            // When
            handle.host.send(OrderSourceManagementIntent.NameChanged(name: "賣"))
            handle.host.send(OrderSourceManagementIntent.NameChanged(name: "賣貨便"))
            handle.host.send(OrderSourceManagementIntent.CancelButtonTapped.shared)
            let asking = handle.host.viewState.form?.addition
            let focusWhileAsking = handle.host.focusedField
            handle.host.send(OrderSourceManagementIntent.DiscardConfirmed.shared)

            // Then
            #expect(asking?.name == "賣貨便")
            #expect(asking?.isDiscardConfirmationPresented == true)
            #expect(focusWhileAsking == .name)
            #expect(handle.host.viewState.form == nil)
            #expect(handle.host.focusedField == nil)
            #expect(handle.close().isEmpty)
        }
    }

    /// 驗證費用數值輸入時焦點不動，移除該列後收起鍵盤而且名稱的輸入保留
    ///
    /// - Throws: 建立資料庫、寫入主檔或關閉資料庫失敗時丟出錯誤
    @Test("費用數值輸入時焦點不動，移除該列後收起鍵盤")
    func send_輸入費用後移除該列_收起鍵盤且名稱保留() async throws {
        try await SharedLedgerTestSupport.withLedger { @MainActor environment in
            // Given
            let service = SharedLookupTestAccess(environment: environment).service
            _ = try await service.addItem(
                .orderSource,
                LookupItemAddition(name: "蝦皮", flags: .none)
            )
            _ = try await service.addFeeItem(.fixture(name: "平台手續費", calculation: .rate))
            let handle = OrderSourceManagementStoreFactory(environment: environment).make()
            handle.host.send(OrderSourceManagementIntent.EditButtonTapped(name: "蝦皮"))
            await waitForForm(of: handle.host)
            handle.host.send(OrderSourceManagementIntent.NameChanged(name: "蝦皮商城"))
            handle.host.send(OrderSourceManagementIntent.FeeAddTapped.shared)
            handle.host.focusedField = .orderSourceFee(feeItemName: "平台手續費")

            // When
            handle.host.send(
                OrderSourceManagementIntent.FeeValueChanged(
                    feeItemName: "平台手續費",
                    value: "12.5"
                )
            )
            let typed = handle.host.viewState.form?.editing
            let focusWhileTyping = handle.host.focusedField
            handle.host.send(OrderSourceManagementIntent.FeeRemoved(feeItemName: "平台手續費"))

            // Then
            #expect(typed?.feeValue(of: "平台手續費") == .literal("12.5"))
            #expect(focusWhileTyping == .orderSourceFee(feeItemName: "平台手續費"))
            #expect(handle.host.viewState.form?.editing?.fees == [])
            #expect(handle.host.viewState.form?.editing?.name == "蝦皮商城")
            #expect(handle.host.focusedField == nil)
            #expect(handle.close().isEmpty)
        }
    }

    /// 驗證 Preview 的 handle 顯示固定內容，送出意圖沒有作用
    @Test("Preview 的 handle 顯示固定內容")
    func previewValue_固定資料_送出意圖沒有作用() {
        // Given
        let handle = OrderSourceManagementStoreFactory.previewValue.make()

        // When
        handle.host.send(OrderSourceManagementIntent.AddButtonTapped.shared)

        // Then
        #expect(handle.host.viewState == OrderSourceManagementViewState.sample)
        #expect(handle.close().isEmpty)
    }
}

// MARK: - Nested Types

private extension OrderSourceManagementStoreFactoryTests {

    /// 送給共用 Store 的意圖
    typealias OrderSourceManagementIntent
        = SharedPresentation.lookups.ordersources.OrderSourceManagementIntent
}

// MARK: - Private Method

private extension OrderSourceManagementStoreFactoryTests {

    /// 等到宿主出現開啟的表單
    ///
    /// - Parameter host: 訂單來源管理頁的宿主
    func waitForForm(of host: OrderSourceManagementStoreFactory.Host) async {
        let observation = Task { await host.observe {} }
        defer { observation.cancel() }
        while host.viewState.form == nil {
            await withCheckedContinuation { continuation in
                withObservationTracking {
                    _ = host.viewState
                } onChange: {
                    // 在改變之前呼叫，恢復之後主執行緒已經換成新的值
                    continuation.resume()
                }
            }
        }
    }
}
