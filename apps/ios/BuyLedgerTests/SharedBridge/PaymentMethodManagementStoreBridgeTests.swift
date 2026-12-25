//
//  PaymentMethodManagementStoreBridgeTests.swift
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

/// Swift 端經外觀類別使用付款方式管理頁共用 Store 的單元測試
///
/// - Note: 狀態沒有送出時串流不會結束，以時間上限讓測試失敗
@MainActor
@Suite(.timeLimit(.minutes(1)))
struct PaymentMethodManagementStoreBridgeTests {

    // spectra-scenario: lookup-management / Add a lookup item
    /// 驗證新增付款方式後表單關閉，清單出現修剪後的名稱與分類
    ///
    /// - Throws: 建立資料庫或讀取串流失敗時丟出錯誤
    @Test("新增付款方式後表單關閉，清單帶出名稱與分類")
    func send_新增付款方式_寫入後關閉表單() async throws {
        try await SharedLedgerTestSupport.withLedger { @MainActor environment in
            // Given
            let facade = environment.object.makePaymentMethodManagementStore()
            facade.send(intent: PaymentMethodManagementIntent.AddTapped.shared)
            facade.send(intent: PaymentMethodManagementIntent.NameChanged(name: " 轉帳 "))
            facade.send(intent: PaymentMethodManagementIntent.BankTransferChanged(isOn: true))

            // When
            facade.send(intent: PaymentMethodManagementIntent.SaveTapped.shared)
            let saved = try await firstViewState(of: facade) {
                $0.form == nil && !$0.paymentMethods.isEmpty
            }
            facade.close()

            // Then
            let expected = PaymentMethodInfo(name: "轉帳", isCardless: false, isBankTransfer: true)
            let catalog = await SharedLookupTestAccess(environment: environment).service.fetchCatalog()
            #expect(saved == .makeSample(paymentMethods: [expected]))
            #expect(catalog.catalog.paymentMethods == [expected])
        }
    }

    // spectra-scenario: lookup-management / Confirmation states the blast radius
    // spectra-scenario: lookup-management / Edit a payment method's name and flags
    /// 驗證取消匯款分類而且有訂單使用時先詢問並帶出筆數，確認後訂單換成新名稱並清掉對帳狀態
    ///
    /// - Throws: 建立資料庫、寫入主檔與訂單或讀取串流失敗時丟出錯誤
    @Test("改變分類先確認筆數，確認後付款方式與訂單一起寫入")
    func send_改變使用中的分類_確認後寫入付款方式與訂單() async throws {
        try await SharedLedgerTestSupport.withLedger { @MainActor environment in
            // Given
            let orders = SharedOrderTestAccess(
                environment: environment,
                makeUUID: { UUID() }
            ).service
            try await addPaymentMethod("轉帳", isBankTransfer: true, to: environment)
            for id in ["A1", "A2"] {
                try await orders.upsertOrder(
                    LedgerOrder.fixture(
                        id: id,
                        paymentMethod: "轉帳",
                        reconciliationStatus: "待對帳"
                    )
                )
            }
            let facade = environment.object.makePaymentMethodManagementStore()
            facade.send(intent: PaymentMethodManagementIntent.EditTapped(name: "轉帳"))
            let opened = try await firstViewState(of: facade) { $0.form != nil }
            facade.send(intent: PaymentMethodManagementIntent.NameChanged(name: "現金"))
            facade.send(intent: PaymentMethodManagementIntent.BankTransferChanged(isOn: false))

            // When
            facade.send(intent: PaymentMethodManagementIntent.SaveTapped.shared)
            let confirming = try await firstViewState(of: facade) { $0.correctionOrderCount != nil }
            facade.send(intent: PaymentMethodManagementIntent.CorrectionConfirmed.shared)
            let saved = try await firstViewState(of: facade) {
                $0.form == nil && $0.names == ["現金"]
            }
            facade.close()

            // Then
            let stored = try await orders.fetchOrders()
            #expect(opened.form == .editing(.makeSample(name: "轉帳", isBankTransfer: true)))
            #expect(confirming.correctionOrderCount == 2)
            #expect(
                confirming.form == .editing(.makeSample(name: "現金", hasUnsavedChanges: true))
            )
            #expect(
                saved == .makeSample(
                    paymentMethods: [
                        PaymentMethodInfo(name: "現金", isCardless: false, isBankTransfer: false),
                    ]
                )
            )
            #expect(stored.map(\.paymentMethod) == ["現金", "現金"])
            #expect(stored.map(\.reconciliationStatus) == ["", ""])
        }
    }

    // spectra-scenario: lookup-management / Declining leaves everything unchanged
    /// 驗證取消更正後表單保留輸入，付款方式與訂單都沒有改變
    ///
    /// - Throws: 建立資料庫、寫入主檔與訂單或讀取串流失敗時丟出錯誤
    @Test("取消更正後表單保留輸入，資料沒有改變")
    func send_取消更正_保留輸入且資料不變() async throws {
        try await SharedLedgerTestSupport.withLedger { @MainActor environment in
            // Given
            let orders = SharedOrderTestAccess(
                environment: environment,
                makeUUID: { UUID() }
            ).service
            try await addPaymentMethod("轉帳", isBankTransfer: true, to: environment)
            try await orders.upsertOrder(
                LedgerOrder.fixture(
                    id: "A1",
                    paymentMethod: "轉帳",
                    reconciliationStatus: "待對帳"
                )
            )
            let facade = environment.object.makePaymentMethodManagementStore()
            facade.send(intent: PaymentMethodManagementIntent.EditTapped(name: "轉帳"))
            _ = try await firstViewState(of: facade) { $0.form != nil }
            facade.send(intent: PaymentMethodManagementIntent.BankTransferChanged(isOn: false))
            facade.send(intent: PaymentMethodManagementIntent.SaveTapped.shared)
            _ = try await firstViewState(of: facade) { $0.correctionOrderCount != nil }

            // When
            facade.send(intent: PaymentMethodManagementIntent.CorrectionCancelled.shared)
            let declined = PaymentMethodManagementViewState(facade.currentState())
            facade.close()

            // Then
            let catalog = await SharedLookupTestAccess(environment: environment).service.fetchCatalog()
            let stored = try await orders.fetchOrders()
            #expect(declined.correctionOrderCount == nil)
            #expect(declined.form == .editing(.makeSample(name: "轉帳", hasUnsavedChanges: true)))
            #expect(
                catalog.catalog.paymentMethods == [
                    PaymentMethodInfo(name: "轉帳", isCardless: false, isBankTransfer: true),
                ]
            )
            #expect(stored.map(\.reconciliationStatus) == ["待對帳"])
        }
    }

    // spectra-scenario: shared-presentation-store / Loading the current content after a conflict
    /// 驗證付款方式在別處修改後存檔時表單留著並標示原因，載入最新內容後換成別處的分類
    ///
    /// - Throws: 建立資料庫、寫入主檔或讀取串流失敗時丟出錯誤
    @Test("別處修改後存檔時標示原因，載入最新內容後可以再編輯")
    func send_別處已修改_標示原因並載入最新內容() async throws {
        try await SharedLedgerTestSupport.withLedger { @MainActor environment in
            // Given
            try await addPaymentMethod("轉帳", to: environment)
            let facade = environment.object.makePaymentMethodManagementStore()
            facade.send(intent: PaymentMethodManagementIntent.EditTapped(name: "轉帳"))
            _ = try await firstViewState(of: facade) { $0.form != nil }
            _ = try await SharedLookupTestAccess(environment: environment).service
                .applyPaymentMethodEdit(
                    "轉帳",
                    "轉帳",
                    PaymentMethodFlags(isCardless: false, isBankTransfer: true)
                )
            facade.send(intent: PaymentMethodManagementIntent.NameChanged(name: "匯款"))

            // When
            facade.send(intent: PaymentMethodManagementIntent.SaveTapped.shared)
            let conflicted = try await firstViewState(of: facade) { hasProblem($0) }
            facade.send(intent: PaymentMethodManagementIntent.LoadLatestTapped.shared)
            let reloaded = try await firstViewState(of: facade) {
                $0.form != nil && !hasProblem($0)
            }
            facade.close()

            // Then
            #expect(
                conflicted.form
                    == .editing(
                        .makeSample(
                            name: "匯款",
                            canSubmit: false,
                            hasUnsavedChanges: true,
                            problem: .changedElsewhere
                        )
                    )
            )
            #expect(reloaded.form == .editing(.makeSample(name: "轉帳", isBankTransfer: true)))
        }
    }

    /// 驗證要編輯的付款方式已不在時沒有開啟表單，改以通知告知
    ///
    /// - Throws: 建立資料庫或讀取串流失敗時丟出錯誤
    @Test("要編輯的付款方式已不在時顯示通知")
    func send_編輯已刪除的付款方式_顯示通知() async throws {
        try await SharedLedgerTestSupport.withLedger { @MainActor environment in
            // Given
            let facade = environment.object.makePaymentMethodManagementStore()

            // When
            facade.send(intent: PaymentMethodManagementIntent.EditTapped(name: "轉帳"))
            let notified = try await firstViewState(of: facade) { $0.notice != nil }
            facade.send(intent: PaymentMethodManagementIntent.NoticeDismissed.shared)
            let dismissed = PaymentMethodManagementViewState(facade.currentState())
            facade.close()

            // Then
            #expect(notified.notice == .removedElsewhere)
            #expect(notified.form == nil)
            #expect(dismissed.notice == nil)
        }
    }

    /// 驗證這一頁不會送出輸出，關閉後再送出意圖不改變狀態
    ///
    /// - Throws: 建立資料庫或讀取串流失敗時丟出錯誤
    @Test("沒有輸出，關閉後送出意圖沒有作用")
    func close_關閉後_沒有輸出而且送出意圖沒有作用() async throws {
        try await SharedLedgerTestSupport.withLedger { @MainActor environment in
            // Given
            let facade = environment.object.makePaymentMethodManagementStore()
            var outputCount: Int64?
            facade.send(intent: PaymentMethodManagementIntent.AddTapped.shared)
            facade.send(intent: PaymentMethodManagementIntent.NameChanged(name: "關閉前"))
            for try await count in facade.outputSequence.asAsyncSequence() {
                outputCount = count
                break
            }

            // When
            facade.close()
            facade.send(intent: PaymentMethodManagementIntent.NameChanged(name: "關閉後"))
            facade.close()

            // Then
            let viewState = PaymentMethodManagementViewState(facade.currentState())
            #expect(outputCount == 0)
            #expect(facade.takeOutputs().isEmpty)
            #expect(viewState.form?.name == "關閉前")
        }
    }
}

// MARK: - Nested Types

private extension PaymentMethodManagementStoreBridgeTests {

    /// 送給共用 Store 的意圖
    typealias PaymentMethodManagementIntent
        = SharedPresentation.lookups.paymentmethods.PaymentMethodManagementIntent
}

// MARK: - Private Method

private extension PaymentMethodManagementStoreBridgeTests {

    /// 寫入一個付款方式
    ///
    /// - Parameters:
    ///   - name: 付款方式名稱
    ///   - isBankTransfer: 是否為銀行匯款
    ///   - environment: 使用共用資料庫的共用物件
    /// - Throws: 寫入失敗時丟出錯誤
    func addPaymentMethod(
        _ name: String,
        isBankTransfer: Bool = false,
        to environment: KotlinReference<SharedEnvironment>
    ) async throws {
        _ = try await SharedLookupTestAccess(environment: environment).service.addItem(
            .paymentMethod,
            LookupItemAddition(
                name: name,
                flags: PaymentMethodFlags(isCardless: false, isBankTransfer: isBankTransfer)
            )
        )
    }

    /// 編輯表單是否標示了沒有存成功的原因
    ///
    /// - Parameter viewState: 畫面值
    /// - Returns: 是否有原因；沒有開啟編輯表單時為 `false`
    func hasProblem(_ viewState: PaymentMethodManagementViewState) -> Bool {
        guard case .editing(let form) = viewState.form else {
            return false
        }
        return form.problem != nil
    }

    /// 等到狀態符合條件
    ///
    /// - Parameters:
    ///   - facade: 付款方式管理頁的共用 Store
    ///   - condition: 要等的條件
    /// - Returns: 第一個符合條件的畫面值；串流提前結束時是目前的畫面值
    /// - Throws: 讀取串流失敗時丟出錯誤
    func firstViewState(
        of facade: SharedPresentation.lookups.paymentmethods.PaymentMethodManagementStoreFacade,
        where condition: (_ viewState: PaymentMethodManagementViewState) -> Bool
    ) async throws -> PaymentMethodManagementViewState {
        for try await state in facade.state.asAsyncSequence() {
            let viewState = PaymentMethodManagementViewState(state)
            if condition(viewState) {
                return viewState
            }
        }
        return PaymentMethodManagementViewState(facade.currentState())
    }
}
