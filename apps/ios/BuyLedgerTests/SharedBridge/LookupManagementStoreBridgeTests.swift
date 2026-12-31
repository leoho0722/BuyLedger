//
//  LookupManagementStoreBridgeTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerShared
import BuyLedgerSharedData
import BuyLedgerSharedPresentation
import Foundation
import KotlinCoroutineSupport
import Testing

@testable import BuyLedger

/// 從 Swift 使用商品類別與對帳狀態管理頁共用 Store 的單元測試
///
/// - Note: 狀態沒有送出時串流不會結束，以時間上限讓測試失敗
@MainActor
@Suite(.timeLimit(.hangLimit))
struct LookupManagementStoreBridgeTests {

    // spectra-scenario: lookup-management / Add a lookup item
    /// 驗證新增類別後表單關閉而且清單出現修剪後的名稱
    ///
    /// - Throws: 建立資料庫或讀取串流失敗時丟出錯誤
    @Test("新增類別後表單關閉，清單出現修剪後的名稱")
    func send_新增類別_寫入後關閉表單() async throws {
        try await SharedTestLedger().withEnvironment { environment in
            // Given
            let store = environment.object.makeLookupManagementStore(kind: .CATEGORY)
            store.send(intent: LookupManagementIntent.AddTapped.shared)
            store.send(intent: LookupManagementIntent.NameChanged(name: " 精品 "))
            let edited = LookupManagementViewState(store.currentState())

            // When
            store.send(intent: LookupManagementIntent.SaveTapped.shared)
            let saved = try await firstViewState(of: store) {
                $0.form == nil && !$0.names.isEmpty
            }
            store.close()

            // Then
            let catalog = await SharedLookupTestAccess(environment: environment).fetchCatalog()
            #expect(
                edited.form
                    == .makeSample(name: " 精品 ", canSubmit: true, hasUnsavedChanges: true)
            )
            #expect(saved == .makeSample(names: ["精品"]))
            #expect(catalog.catalog.categories == ["精品"])
        }
    }

    // spectra-scenario: lookup-management / Rename a lookup item
    // spectra-scenario: lookup-management / Renaming reaches every consumer once the write succeeds
    // spectra-scenario: lookup-management / Renaming reaches every consumer once the write succeeds / renaming a reconciliation status
    /// 驗證對帳狀態改名後表單關閉，使用原名稱的訂單在同一次寫入換成新名稱
    ///
    /// - Throws: 建立資料庫、寫入主檔與訂單或讀取串流失敗時丟出錯誤
    @Test("對帳狀態改名後表單關閉，訂單換成新名稱")
    func send_對帳狀態改名_訂單一起改寫() async throws {
        try await SharedTestLedger().withEnvironment { environment in
            // Given
            let access = SharedLookupTestAccess(environment: environment)
            let orders = SharedOrderTestAccess(
                environment: environment,
                makeUUID: { UUID() }
            )
            try await access.putReconciliationStatus("待對帳")
            try await orders.putOrder(
                LedgerOrder.fixture(id: "A1", reconciliationStatus: "待對帳")
            )
            let store = environment.object.makeLookupManagementStore(kind: .RECONCILIATION_STATUS)
            _ = try await firstViewState(of: store) { !$0.names.isEmpty }
            store.send(intent: LookupManagementIntent.EditTapped(name: "待對帳"))
            let opened = LookupManagementViewState(store.currentState())
            store.send(intent: LookupManagementIntent.NameChanged(name: "對帳中"))

            // When
            store.send(intent: LookupManagementIntent.SaveTapped.shared)
            let saved = try await firstViewState(of: store) {
                $0.form == nil && $0.names == ["對帳中"]
            }
            store.close()

            // Then
            let stored = try await orders.fetchOrders()
            #expect(opened.form == .makeSample(originalName: "待對帳"))
            #expect(saved == .makeSample(names: ["對帳中"]))
            #expect(stored.map(\.reconciliationStatus) == ["對帳中"])
        }
    }

    // spectra-scenario: shared-presentation-store / The record was removed
    /// 驗證開啟改名表單後項目在別處刪除時，表單留著、標示原因而且不能再送出
    ///
    /// - Throws: 建立資料庫、寫入主檔或讀取串流失敗時丟出錯誤
    @Test("改名時項目已在別處刪除，表單留著並標示原因")
    func send_改名的項目已刪除_表單標示原因() async throws {
        try await SharedTestLedger().withEnvironment { environment in
            // Given
            let access = SharedLookupTestAccess(environment: environment)
            try await access.putCategory("服飾")
            let store = environment.object.makeLookupManagementStore(kind: .CATEGORY)
            _ = try await firstViewState(of: store) { !$0.names.isEmpty }
            store.send(intent: LookupManagementIntent.EditTapped(name: "服飾"))
            store.send(intent: LookupManagementIntent.NameChanged(name: "衣服"))
            try await access.removeCategory("服飾")

            // When
            store.send(intent: LookupManagementIntent.SaveTapped.shared)
            let rejected = try await firstViewState(of: store) {
                guard let form = $0.form, form.originalName != nil else {
                    return false
                }
                return form.problem != nil
            }
            store.close()

            // Then
            #expect(
                rejected.form
                    == .makeSample(
                        originalName: "服飾",
                        name: "衣服",
                        hasUnsavedChanges: true,
                        problem: .removedElsewhere
                    )
            )
        }
    }

    // spectra-scenario: lookup-management / Delete a lookup item
    /// 驗證確認刪除後項目從清單消失
    ///
    /// - Throws: 建立資料庫、寫入主檔或讀取串流失敗時丟出錯誤
    @Test("確認刪除後項目從清單消失")
    func send_確認刪除_清單移除項目() async throws {
        try await SharedTestLedger().withEnvironment { environment in
            // Given
            try await SharedLookupTestAccess(environment: environment).putCategory("服飾")
            let store = environment.object.makeLookupManagementStore(kind: .CATEGORY)
            _ = try await firstViewState(of: store) { !$0.names.isEmpty }
            store.send(intent: LookupManagementIntent.DeleteTapped(name: "服飾"))
            let confirming = LookupManagementViewState(store.currentState())

            // When
            store.send(intent: LookupManagementIntent.DeleteConfirmed.shared)
            let deleted = try await firstViewState(of: store) { $0.names.isEmpty }
            store.close()

            // Then
            #expect(confirming.deletionCandidate == "服飾")
            #expect(deleted == .makeSample())
        }
    }

    // spectra-scenario: lookup-management / Adding inside the order editor is visible in management
    /// 驗證管理頁開著時，訂單表單的清單新增的類別會出現在管理頁
    ///
    /// - Throws: 建立資料庫、寫入主檔或讀取串流失敗時丟出錯誤
    @Test("其他畫面新增類別後，開著的清單出現新名稱")
    func state_其他畫面新增類別_清單出現新名稱() async throws {
        try await SharedTestLedger().withEnvironment { environment in
            // Given
            let access = SharedLookupTestAccess(environment: environment)
            try await access.putCategory("服飾")
            let store = environment.object.makeLookupManagementStore(kind: .CATEGORY)
            let opened = try await firstViewState(of: store) { !$0.names.isEmpty }

            // When
            try await access.putCategory("精品")
            let updated = try await firstViewState(of: store) { $0.names.count == 2 }
            store.close()

            // Then
            #expect(opened == .makeSample(names: ["服飾"]))
            #expect(Set(updated.names) == ["服飾", "精品"])
        }
    }

    /// 驗證這一頁不會送出輸出，關閉後再送出意圖不改變狀態
    ///
    /// - Throws: 建立資料庫或讀取串流失敗時丟出錯誤
    @Test("沒有輸出，關閉後送出意圖沒有作用")
    func close_關閉後_沒有輸出而且送出意圖沒有作用() async throws {
        try await SharedTestLedger().withEnvironment { environment in
            // Given
            let store = environment.object.makeLookupManagementStore(kind: .CATEGORY)
            var outputCount: Int64?
            store.send(intent: LookupManagementIntent.AddTapped.shared)
            store.send(intent: LookupManagementIntent.NameChanged(name: "關閉前"))
            for try await count in store.outputSequence.asAsyncSequence() {
                outputCount = count
                break
            }

            // When
            store.close()
            store.send(intent: LookupManagementIntent.NameChanged(name: "關閉後"))
            store.close()

            // Then
            #expect(outputCount == 0)
            #expect(store.takeOutputs().isEmpty)
            #expect(LookupManagementViewState(store.currentState()).form?.name == "關閉前")
        }
    }
}

// MARK: - Nested Types

private extension LookupManagementStoreBridgeTests {

    /// 送給共用 Store 的意圖
    typealias LookupManagementIntent
        = SharedPresentation.lookups.management.LookupManagementIntent
}

// MARK: - Private Method

private extension LookupManagementStoreBridgeTests {

    /// 等到狀態符合條件
    ///
    /// - Parameters:
    ///   - store: 主檔管理頁的共用 Store
    ///   - condition: 要等的條件
    /// - Returns: 第一個符合條件的畫面值；串流提前結束時是目前的畫面值
    /// - Throws: 讀取串流失敗時丟出錯誤
    func firstViewState(
        of store: SharedPresentation.lookups.management.LookupManagementStore,
        where condition: (_ viewState: LookupManagementViewState) -> Bool
    ) async throws -> LookupManagementViewState {
        for try await state in store.state.asAsyncSequence() {
            let viewState = LookupManagementViewState(state)
            if condition(viewState) {
                return viewState
            }
        }
        return LookupManagementViewState(store.currentState())
    }
}
