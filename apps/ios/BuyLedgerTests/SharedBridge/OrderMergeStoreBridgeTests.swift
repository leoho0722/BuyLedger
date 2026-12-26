//
//  OrderMergeStoreBridgeTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerShared
import BuyLedgerSharedPresentation
import Foundation
import KotlinCoroutineSupport
import Testing

@testable import BuyLedger

/// Swift 端經外觀類別使用合併訂單共用 Store 的單元測試
///
/// - Note: 狀態或輸出沒有送出時串流不會結束，以時間上限讓測試失敗
@MainActor
@Suite(.timeLimit(.minutes(1)))
struct OrderMergeStoreBridgeTests {

    // MARK: - Properties

    /// 收下讀不懂的欄位紀錄
    private let faults = EventLog()

    /// 測試使用的數值讀取器，紀錄寫進 `faults`
    private let reader: SharedFieldReader

    // MARK: - Init

    /// 建立把紀錄寫進 `faults` 的讀取器
    init() {
        let faults = faults
        reader = SharedFieldReader(screenName: "合併訂單", record: { faults.append($0) })
    }

    /// 驗證候選清單不含主訂單，選一筆後交出兩筆編號，輸出只能取走一次
    ///
    /// - Throws: 建立資料庫、寫入訂單或讀取串流失敗時丟出錯誤
    @Test("選擇候選訂單後交出兩筆編號，輸出只取走一次")
    func makeOrderMergeStore_選擇候選訂單_交出兩筆編號一次() async throws {
        try await withLoadedCandidates { facade in
            // Given
            let opened = OrderMergeViewState(facade.currentState(), reader: reader)

            // When
            facade.send(intent: OrderMergeIntent.CandidateTapped(orderId: "O2"))
            for try await count in facade.outputSequence.asAsyncSequence() where count > 0 {
                break
            }
            let outputs = facade.takeOutputs().map { OrderMergeViewOutput($0) }
            let remaining = facade.takeOutputs().map { OrderMergeViewOutput($0) }

            // Then
            let seed = SharedPresentation.orderedit.OrderEditSeed.Merge(
                primaryId: "O1",
                secondaryId: "O2",
                keptPhotoHashes: []
            )
            #expect(Set(candidateIDs(in: opened)) == ["O2", "O3"])
            #expect(outputs == [.completed(seed: OrderFormSeed(seed))])
            #expect(remaining == [])
            #expect(faults.events == [])
        }
    }

    /// 驗證關閉後丟棄還沒取走的輸出，再送出搜尋文字不改變狀態
    ///
    /// - Throws: 建立資料庫、寫入訂單或讀取串流失敗時丟出錯誤
    @Test("關閉後沒有輸出而且送出意圖沒有作用")
    func close_有還沒取走的輸出_關閉後沒有輸出() async throws {
        try await withLoadedCandidates { facade in
            // Given
            facade.send(intent: OrderMergeIntent.SearchTextChanged(text: "O2"))
            let searched = OrderMergeViewState(facade.currentState(), reader: reader)
            facade.send(intent: OrderMergeIntent.CancelTapped.shared)

            // When
            facade.close()
            facade.send(intent: OrderMergeIntent.SearchTextChanged(text: "關閉後的文字"))
            let outputsAfterClose = facade.takeOutputs().map { OrderMergeViewOutput($0) }

            // Then
            #expect(candidateIDs(in: searched) == ["O2"])
            #expect(outputsAfterClose == [])
            #expect(facade.currentState().searchText == "O2")
        }
    }
}

// MARK: - Nested Types

private extension OrderMergeStoreBridgeTests {

    /// 送給合併訂單共用 Store 的意圖
    typealias OrderMergeIntent = SharedPresentation.ordermerge.OrderMergeIntent
}

// MARK: - Private Method

private extension OrderMergeStoreBridgeTests {

    /// 寫入同客戶、同幣別的三筆訂單，等主訂單 `O1` 的候選清單讀完後執行測試，結束時關閉
    ///
    /// - Parameter body: 使用合併訂單共用 Store 的測試
    /// - Throws: 建立資料庫、寫入訂單、讀取串流或 `body` 失敗時丟出錯誤
    func withLoadedCandidates(
        _ body: @MainActor (
            SharedPresentation.ordermerge.OrderMergeStoreFacade
        ) async throws -> Void
    ) async throws {
        try await SharedLedgerTestSupport.withLedger { @MainActor environment in
            let service = SharedOrderTestAccess(
                environment: environment,
                makeUUID: { UUID() }
            ).service
            for orderID in ["O1", "O2", "O3"] {
                try await service.createOrder(.fixture(id: orderID, status: .confirmed))
            }
            let facade = environment.object.makeOrderMergeStore(primaryId: "O1")
            for try await state in facade.state.asAsyncSequence() {
                if OrderMergeViewState(state, reader: reader).content != .loading {
                    break
                }
            }
            try await body(facade)
            facade.close()
        }
    }

    /// 取出目前列出的候選訂單
    ///
    /// - Parameter viewState: 合併訂單的畫面值
    /// - Returns: 依顯示順序的訂單編號；還沒讀到或讀取失敗時是空陣列
    func candidateIDs(in viewState: OrderMergeViewState) -> [LedgerOrder.ID] {
        guard case .loaded(let sections) = viewState.content else {
            return []
        }
        return sections.flatMap(\.candidates).map(\.id)
    }
}
