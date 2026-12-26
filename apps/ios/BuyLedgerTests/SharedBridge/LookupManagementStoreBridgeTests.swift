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

/// Swift 端經外觀類別使用商品類別與對帳狀態管理頁共用 Store 的單元測試
///
/// - Note: 狀態沒有送出時串流不會結束，以時間上限讓測試失敗
@MainActor
@Suite(.timeLimit(.minutes(1)))
struct LookupManagementStoreBridgeTests {

    // spectra-scenario: lookup-management / Add a lookup item
    /// 驗證新增類別後表單關閉而且清單出現修剪後的名稱
    ///
    /// - Throws: 建立資料庫或讀取串流失敗時丟出錯誤
    @Test("新增類別後表單關閉，清單出現修剪後的名稱")
    func send_新增類別_寫入後關閉表單() async throws {
        try await SharedLedgerTestSupport.withLedger { @MainActor environment in
            // Given
            let facade = environment.object.makeLookupManagementStore(kind: .CATEGORY)
            facade.send(intent: LookupManagementIntent.AddTapped.shared)
            facade.send(intent: LookupManagementIntent.NameChanged(name: " 精品 "))
            let edited = LookupManagementViewState(facade.currentState())

            // When
            facade.send(intent: LookupManagementIntent.SaveTapped.shared)
            let saved = try await firstViewState(of: facade) {
                $0.form == nil && !$0.names.isEmpty
            }
            facade.close()

            // Then
            let catalog = await SharedLookupTestAccess(environment: environment).service.fetchCatalog()
            #expect(
                edited.form
                    == .addition(
                        .makeSample(name: " 精品 ", canSubmit: true, hasUnsavedChanges: true)
                    )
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
        try await SharedLedgerTestSupport.withLedger { @MainActor environment in
            // Given
            let service = SharedLookupTestAccess(environment: environment).service
            let orders = SharedOrderTestAccess(
                environment: environment,
                makeUUID: { UUID() }
            ).service
            _ = try await service.addItem(
                .reconciliationStatus,
                LookupItemAddition(name: "待對帳", flags: .none)
            )
            try await orders.upsertOrder(
                LedgerOrder.fixture(id: "A1", reconciliationStatus: "待對帳")
            )
            let facade = environment.object.makeLookupManagementStore(kind: .RECONCILIATION_STATUS)
            _ = try await firstViewState(of: facade) { !$0.names.isEmpty }
            facade.send(intent: LookupManagementIntent.RenameTapped(name: "待對帳"))
            let opened = LookupManagementViewState(facade.currentState())
            facade.send(intent: LookupManagementIntent.NameChanged(name: "對帳中"))

            // When
            facade.send(intent: LookupManagementIntent.SaveTapped.shared)
            let saved = try await firstViewState(of: facade) {
                $0.form == nil && $0.names == ["對帳中"]
            }
            facade.close()

            // Then
            let stored = try await orders.fetchOrders()
            #expect(opened.form == .renaming(.makeSample(originalName: "待對帳")))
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
        try await SharedLedgerTestSupport.withLedger { @MainActor environment in
            // Given
            let service = SharedLookupTestAccess(environment: environment).service
            _ = try await service.addItem(
                .category,
                LookupItemAddition(name: "服飾", flags: .none)
            )
            let facade = environment.object.makeLookupManagementStore(kind: .CATEGORY)
            _ = try await firstViewState(of: facade) { !$0.names.isEmpty }
            facade.send(intent: LookupManagementIntent.RenameTapped(name: "服飾"))
            facade.send(intent: LookupManagementIntent.NameChanged(name: "衣服"))
            _ = try await service.removeItem(.category, "服飾")

            // When
            facade.send(intent: LookupManagementIntent.SaveTapped.shared)
            let rejected = try await firstViewState(of: facade) {
                guard case .renaming(let form) = $0.form else {
                    return false
                }
                return form.problem != nil
            }
            facade.close()

            // Then
            #expect(
                rejected.form
                    == .renaming(
                        .makeSample(
                            originalName: "服飾",
                            name: "衣服",
                            hasUnsavedChanges: true,
                            problem: .removedElsewhere
                        )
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
        try await SharedLedgerTestSupport.withLedger { @MainActor environment in
            // Given
            _ = try await SharedLookupTestAccess(environment: environment).service.addItem(
                .category,
                LookupItemAddition(name: "服飾", flags: .none)
            )
            let facade = environment.object.makeLookupManagementStore(kind: .CATEGORY)
            _ = try await firstViewState(of: facade) { !$0.names.isEmpty }
            facade.send(intent: LookupManagementIntent.DeleteTapped(name: "服飾"))
            let confirming = LookupManagementViewState(facade.currentState())

            // When
            facade.send(intent: LookupManagementIntent.DeleteConfirmed.shared)
            let deleted = try await firstViewState(of: facade) { $0.names.isEmpty }
            facade.close()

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
        try await SharedLedgerTestSupport.withLedger { @MainActor environment in
            // Given
            let service = SharedLookupTestAccess(environment: environment).service
            _ = try await service.addItem(
                .category,
                LookupItemAddition(name: "服飾", flags: .none)
            )
            let facade = environment.object.makeLookupManagementStore(kind: .CATEGORY)
            let opened = try await firstViewState(of: facade) { !$0.names.isEmpty }

            // When
            _ = try await service.addItem(
                .category,
                LookupItemAddition(name: "精品", flags: .none)
            )
            let updated = try await firstViewState(of: facade) { $0.names.count == 2 }
            facade.close()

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
        try await SharedLedgerTestSupport.withLedger { @MainActor environment in
            // Given
            let facade = environment.object.makeLookupManagementStore(kind: .CATEGORY)
            var outputCount: Int64?
            facade.send(intent: LookupManagementIntent.AddTapped.shared)
            facade.send(intent: LookupManagementIntent.NameChanged(name: "關閉前"))
            for try await count in facade.outputSequence.asAsyncSequence() {
                outputCount = count
                break
            }

            // When
            facade.close()
            facade.send(intent: LookupManagementIntent.NameChanged(name: "關閉後"))
            facade.close()

            // Then
            #expect(outputCount == 0)
            #expect(facade.takeOutputs().isEmpty)
            #expect(LookupManagementViewState(facade.currentState()).form?.name == "關閉前")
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
    ///   - facade: 主檔管理頁的共用 Store
    ///   - condition: 要等的條件
    /// - Returns: 第一個符合條件的畫面值；串流提前結束時是目前的畫面值
    /// - Throws: 讀取串流失敗時丟出錯誤
    func firstViewState(
        of facade: SharedPresentation.lookups.management.LookupManagementStoreFacade,
        where condition: (_ viewState: LookupManagementViewState) -> Bool
    ) async throws -> LookupManagementViewState {
        for try await state in facade.state.asAsyncSequence() {
            let viewState = LookupManagementViewState(state)
            if condition(viewState) {
                return viewState
            }
        }
        return LookupManagementViewState(facade.currentState())
    }
}
