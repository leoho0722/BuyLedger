//
//  OrderListStoreBridgeTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerShared
import BuyLedgerSharedCoreModel
import BuyLedgerSharedPresentation
import Foundation
import KotlinCoroutineSupport
import Testing

@testable import BuyLedger

/// Swift 端經外觀類別使用訂單清單共用 Store 的單元測試
///
/// - Note: 狀態沒有送出時串流不會結束，以時間上限讓測試失敗
@MainActor
@Suite(.timeLimit(.minutes(1)))
struct OrderListStoreBridgeTests {

    // spectra-scenario: shared-presentation-store / Typing in a search field
    /// 驗證資料沒有改變時，搜尋前後的每一列都是同一個物件，`SharedRowCache` 才能沿用對映過的列
    ///
    /// - Throws: 建立資料庫、寫入訂單或讀取串流失敗時丟出錯誤
    @Test("輸入搜尋文字時每一列沿用同一個物件")
    func send_搜尋文字_沿用同一個列物件() async throws {
        try await withLoadedList(orderIDs: ["KEEP-1", "KEEP-2", "HIDE"]) { facade, _ in
            // Given
            let rows = facade.currentState().sections.flatMap(\.rows)
            let rowsByID = Dictionary(uniqueKeysWithValues: rows.map { ($0.id, $0) })

            // When
            facade.send(intent: OrderListIntent.SearchTextChanged(text: "keep"))
            let matches = facade.currentState().sections.flatMap(\.rows)
            facade.send(intent: OrderListIntent.SearchTextChanged(text: ""))
            let restored = facade.currentState().sections.flatMap(\.rows)

            // Then
            #expect(Set(matches.map(\.id)) == ["KEEP-1", "KEEP-2"])
            #expect(matches.allSatisfy { rowsByID[$0.id] === $0 })
            #expect(Set(restored.map(\.id)) == ["KEEP-1", "KEEP-2", "HIDE"])
            #expect(restored.allSatisfy { rowsByID[$0.id] === $0 })
        }
    }

    // spectra-scenario: shared-presentation-store / The data changes
    /// 驗證改狀態後在背景重新讀取並建立列，完成之前仍是原本的列，完成後每一列都是新的物件
    ///
    /// - Throws: 建立資料庫、寫入訂單或讀取串流失敗時丟出錯誤
    @Test("訂單改變後，新的列完成之前保留原本的列")
    func send_改變訂單狀態_新的列完成前保留原本的列() async throws {
        try await withLoadedList(orderIDs: ["A0001", "A0002"]) { facade, _ in
            // Given
            let initial = facade.currentState()

            // When
            facade.send(
                intent: OrderListIntent.StatusChangeRequested(orderId: "A0001", status: .ARRIVED)
            )
            // 送出後還沒有讓出主執行緒，這時一定還沒有新的列
            var pendingRows = [facade.currentState().rows]
            for try await state in facade.state.asAsyncSequence() {
                guard state.rowsGeneration == initial.rowsGeneration else {
                    break
                }
                pendingRows.append(state.rows)
            }
            let rebuilt = facade.currentState()

            // Then
            #expect(
                pendingRows.allSatisfy { rows in
                    rows.count == 2 && zip(rows, initial.rows).allSatisfy { $0 === $1 }
                }
            )
            #expect(rebuilt.rows.map(\.id) == initial.rows.map(\.id))
            #expect(rebuilt.rows.first { $0.id == "A0001" }?.status == .ARRIVED)
            #expect(zip(rebuilt.rows, initial.rows).allSatisfy { $0 !== $1 })
        }
    }

    // spectra-scenario: shared-presentation-store / The orders of a customer are opened after a change
    /// 驗證離開分頁期間訂單有變更時，指定客戶之後要等回到分頁整理好，才交出一次篩選改變的輸出
    ///
    /// - Throws: 建立資料庫、寫入訂單或讀取串流失敗時丟出錯誤
    @Test("離開分頁期間訂單有變更時，整理好才交出篩選改變的輸出")
    func send_離開期間訂單變更後指定客戶_整理好才交出輸出() async throws {
        try await withLoadedList(orderIDs: ["O1"]) { facade, service in
            // Given
            let request = OrderListIntent.CustomerOrdersRequested(
                customerName: LedgerOrder.fixture().customer.name
            )
            facade.send(intent: OrderListIntent.TabVisibilityChanged(isVisible: false))
            try await service.createOrder(.fixture(id: "O2", status: .confirmed))

            // When
            // 讀到新的訂單時狀態會改變；相同的條件不改變狀態，所以只會再收到讀到訂單的那一次
            for try await _ in facade.state.asAsyncSequence() {
                _ = facade.takeOutputs()
                facade.send(intent: request)
                if facade.currentState().isFilterResultPending {
                    break
                }
            }
            let pendingOutputs = facade.takeOutputs().map { OrderListViewOutput($0) }
            facade.send(intent: OrderListIntent.TabVisibilityChanged(isVisible: true))
            // 輸出總數是累計的，等待期間取走的也算在內，所以改看狀態
            for try await state in facade.state.asAsyncSequence()
            where !state.isFilterResultPending {
                break
            }
            let outputs = facade.takeOutputs().map { OrderListViewOutput($0) }
            let state = facade.currentState()

            // Then
            #expect(pendingOutputs.isEmpty)
            #expect(outputs == [.filtersChanged])
            #expect(!state.isFilterResultPending)
            #expect(Set(state.rows.map(\.id)) == ["O1", "O2"])
        }
    }

    /// 驗證輸出只能取走一次，關閉後丟棄還沒取走的輸出，再送出意圖不改變狀態
    ///
    /// - Throws: 建立資料庫、寫入訂單或讀取串流失敗時丟出錯誤
    @Test("輸出只取走一次，關閉後沒有輸出而且送出意圖沒有作用")
    func close_有還沒取走的輸出_關閉後沒有輸出() async throws {
        try await withLoadedList(orderIDs: ["A0001"]) { facade, _ in
            // Given
            facade.send(intent: OrderListIntent.EditOrderTapped(orderId: "A0001"))
            for try await count in facade.outputSequence.asAsyncSequence() where count > 0 {
                break
            }
            let outputs = facade.takeOutputs().map { OrderListViewOutput($0) }
            let remaining = facade.takeOutputs().map { OrderListViewOutput($0) }
            facade.send(intent: OrderListIntent.EditOrderTapped(orderId: "A0001"))

            // When
            facade.close()
            facade.send(intent: OrderListIntent.SearchTextChanged(text: "關閉後的文字"))
            let outputsAfterClose = facade.takeOutputs().map { OrderListViewOutput($0) }

            // Then
            #expect(
                outputs == [
                    .navigate(.orderForm(OrderFormSeed(OrderEditSeed.Existing(orderId: "A0001")))),
                ]
            )
            #expect(remaining == [])
            #expect(outputsAfterClose == [])
            #expect(facade.currentState().searchText == "")
        }
    }
}

// MARK: - Nested Types

private extension OrderListStoreBridgeTests {

    /// 送給訂單清單共用 Store 的意圖
    typealias OrderListIntent = SharedPresentation.orderlist.OrderListIntent

    /// 開啟訂單表單的方式
    typealias OrderEditSeed = SharedPresentation.orderedit.OrderEditSeed
}

// MARK: - Private Method

private extension OrderListStoreBridgeTests {

    /// 建立有這些訂單的共用資料庫，等清單讀完訂單後執行測試，結束時關閉
    ///
    /// - Parameters:
    ///   - orderIDs: 要寫入的訂單編號，狀態都是已確認
    ///   - body: 使用訂單清單共用 Store 的測試，另外收到寫入同一個資料庫的訂單 Service
    /// - Throws: 建立資料庫、寫入訂單、讀取串流或 `body` 失敗時丟出錯誤
    func withLoadedList(
        orderIDs: [LedgerOrder.ID],
        _ body: @MainActor (
            SharedPresentation.orderlist.OrderListStoreFacade,
            OrderService
        ) async throws -> Void
    ) async throws {
        try await SharedLedgerTestSupport.withLedger { @MainActor environment in
            let service = SharedOrderTestAccess(
                environment: environment,
                makeUUID: { UUID() }
            ).service
            for orderID in orderIDs {
                try await service.createOrder(.fixture(id: orderID, status: .confirmed))
            }
            let facade = environment.object.makeOrderListStore()
            for try await state in facade.state.asAsyncSequence() where state.loadState == .LOADED {
                break
            }
            try await body(facade, service)
            facade.close()
        }
    }
}
