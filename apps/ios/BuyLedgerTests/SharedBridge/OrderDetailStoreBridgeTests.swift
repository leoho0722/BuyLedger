//
//  OrderDetailStoreBridgeTests.swift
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

/// Swift 端經外觀類別使用訂單詳情共用 Store 的單元測試
///
/// - Note: 狀態沒有送出時串流不會結束，以時間上限讓測試失敗
@MainActor
@Suite(.timeLimit(.hangLimit))
struct OrderDetailStoreBridgeTests {

    // MARK: - Properties

    /// 收下讀不懂的欄位紀錄
    private let faults = EventLog()

    /// 測試使用的數值讀取器，紀錄寫進 `faults`
    private let reader: SharedFieldReader

    // MARK: - Init

    /// 建立把紀錄寫進 `faults` 的讀取器
    init() {
        let faults = faults
        reader = SharedFieldReader(screenName: "訂單詳情", record: { faults.append($0) })
    }

    /// 驗證開啟時讀出指定的訂單，改狀態後經串流收到新的內容，金額都讀得懂
    ///
    /// - Throws: 建立資料庫、寫入訂單或讀取串流失敗時丟出錯誤
    @Test("改狀態後經串流收到新的詳情")
    func makeOrderDetailStore_改狀態_串流送出新的詳情() async throws {
        try await SharedLedgerTestSupport.withLedger { environment in
            // Given
            try await seedOrders(["A0001", "A0002"], in: environment)
            let facade = environment.object.makeOrderDetailStore(orderId: "A0002")
            let initial = OrderDetailViewState(facade.currentState(), reader: reader)
            let opened = try await firstViewState(of: facade) { loadedContent(of: $0) != nil }

            // When
            facade.send(intent: OrderDetailIntent.StatusSelected(status: .ARRIVED))
            let updated = try await firstViewState(of: facade) {
                loadedContent(of: $0)?.status == .arrived && !$0.isSaving
            }
            facade.close()

            // Then
            #expect(initial.content == .loading)
            #expect(loadedContent(of: opened)?.id == "A0002")
            #expect(loadedContent(of: opened)?.status == .confirmed)
            #expect(loadedContent(of: updated)?.id == "A0002")
            #expect(faults.events == [])
        }
    }

    /// 驗證共用 Store 算出的成本拆解經串流讀出時，固定項目與費用的種類、名稱、位置與金額都正確，費用依名稱排序
    ///
    /// - Throws: 建立資料庫、寫入訂單或讀取串流失敗時丟出錯誤
    @Test("由共用 Store 產生的成本拆解讀得出種類與金額")
    func makeOrderDetailStore_有運費與兩筆費用_讀出成本拆解的種類與金額() async throws {
        try await SharedLedgerTestSupport.withLedger { environment in
            // Given
            let identifiers = UUIDSequence()
            let access = SharedOrderTestAccess(
                environment: environment,
                makeUUID: { identifiers.next() }
            )
            try await access.putOrder(
                .fixture(
                    id: "A0001",
                    itemCost: 1_000,
                    internationalShipping: 50,
                    chargedAmount: 2_000,
                    feeEntries: [
                        makeFixedFee(name: "包材費", value: 30),
                        makeFixedFee(name: "代收費", value: 20),
                    ]
                )
            )
            let facade = environment.object.makeOrderDetailStore(orderId: "A0001")

            // When
            let opened = try await firstViewState(of: facade) { loadedContent(of: $0) != nil }
            facade.close()

            // Then
            let breakdown = try #require(loadedContent(of: opened)?.costBreakdown)
            #expect(breakdown.totalCost == 1_100)
            #expect(
                breakdown.components.map(\.kind) == [
                    .itemCost,
                    .internationalShipping,
                    .fee(name: "代收費", index: 0),
                    .fee(name: "包材費", index: 1),
                ]
            )
            #expect(breakdown.components.map(\.amount) == [1_000, 50, 20, 30])
            #expect(faults.events == [])
        }
    }

    /// 驗證輸出只能取走一次，關閉後丟棄還沒取走的輸出，再送出意圖沒有作用
    ///
    /// - Throws: 建立資料庫、寫入訂單或讀取串流失敗時丟出錯誤
    @Test("輸出只取走一次，關閉後沒有輸出而且送出意圖沒有作用")
    func close_有還沒取走的輸出_關閉後沒有輸出() async throws {
        try await SharedLedgerTestSupport.withLedger { environment in
            // Given
            try await seedOrders(["A0001"], in: environment)
            let facade = environment.object.makeOrderDetailStore(orderId: "A0001")
            _ = try await firstViewState(of: facade) { loadedContent(of: $0) != nil }
            facade.send(intent: OrderDetailIntent.MergeTapped.shared)
            for try await count in facade.outputSequence.asAsyncSequence() where count > 0 {
                break
            }
            let outputs = facade.takeOutputs().map { OrderDetailViewOutput($0) }
            let remaining = facade.takeOutputs().map { OrderDetailViewOutput($0) }
            facade.send(intent: OrderDetailIntent.MergeTapped.shared)

            // When
            facade.close()
            facade.send(intent: OrderDetailIntent.DeleteTapped.shared)
            let outputsAfterClose = facade.takeOutputs().map { OrderDetailViewOutput($0) }

            // Then
            #expect(outputs == [.navigate(.orderMerge(primaryID: "A0001"))])
            #expect(remaining == [])
            #expect(outputsAfterClose == [])
            #expect(!facade.currentState().isConfirmingDeletion)
        }
    }
}

// MARK: - Nested Types

private extension OrderDetailStoreBridgeTests {

    /// 送給訂單詳情共用 Store 的意圖
    typealias OrderDetailIntent = SharedPresentation.orderdetail.OrderDetailIntent
}

// MARK: - Private Method

private extension OrderDetailStoreBridgeTests {

    /// 寫入指定編號的訂單，狀態都是已確認
    ///
    /// - Parameters:
    ///   - orderIDs: 要寫入的訂單編號
    ///   - environment: 共用物件
    /// - Throws: 寫入失敗時丟出錯誤
    func seedOrders(
        _ orderIDs: [LedgerOrder.ID],
        in environment: KotlinReference<SharedEnvironment>
    ) async throws {
        let access = SharedOrderTestAccess(environment: environment, makeUUID: { UUID() })
        for orderID in orderIDs {
            try await access.putOrder(.fixture(id: orderID, status: .confirmed))
        }
    }

    /// 建立一筆固定金額的費用
    ///
    /// - Parameters:
    ///   - name: 費用名稱
    ///   - value: 金額
    /// - Returns: 費用
    func makeFixedFee(name: String, value: Decimal) -> OrderFeeEntry {
        OrderFeeEntry(
            name: name,
            calculation: .fixedAmount,
            rateBase: .chargedAmount,
            rounding: .roundDown,
            value: value,
            origin: .orderSource
        )
    }

    /// 取出已經讀到的訂單
    ///
    /// - Parameter viewState: 訂單詳情的畫面值
    /// - Returns: 訂單的顯示內容；還沒讀到或讀取失敗時為 `nil`
    func loadedContent(of viewState: OrderDetailViewState) -> OrderDetailContent? {
        guard case .loaded(let content) = viewState.content else {
            return nil
        }
        return content
    }

    /// 等到狀態符合條件
    ///
    /// - Parameters:
    ///   - facade: 訂單詳情的共用 Store
    ///   - condition: 要等的條件
    /// - Returns: 第一個符合條件的畫面值；串流提前結束時是目前的畫面值
    /// - Throws: 讀取串流失敗時丟出錯誤
    func firstViewState(
        of facade: SharedPresentation.orderdetail.OrderDetailStoreFacade,
        where condition: (_ viewState: OrderDetailViewState) -> Bool
    ) async throws -> OrderDetailViewState {
        for try await state in facade.state.asAsyncSequence() {
            let viewState = OrderDetailViewState(state, reader: reader)
            if condition(viewState) {
                return viewState
            }
        }
        return OrderDetailViewState(facade.currentState(), reader: reader)
    }
}
