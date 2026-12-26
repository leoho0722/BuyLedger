//
//  OrderEditOptionDraftTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerShared
import BuyLedgerSharedPresentation
import Foundation
import Testing

@testable import BuyLedger

/// `OrderEditOptionDraft` 的單元測試，涵蓋由真的共用 Store 新增各種主檔選項並選起，以及新增失敗
///
/// - Note: 狀態沒有出現時以時間上限讓測試失敗
@MainActor
@Suite(.timeLimit(.minutes(1)))
struct OrderEditOptionDraftTests {

    // spectra-scenario: order-reconciliation-status / Add a reconciliation status via the alert
    /// 驗證由選擇器新增類別、訂單來源與對帳狀態後寫入主檔並選起，選擇器關閉
    ///
    /// - Throws: 建立或關閉資料庫失敗時丟出錯誤
    @Test("新增名稱主檔後選起新的選項")
    func submissionIntents_名稱主檔_寫入並選起() async throws {
        try await SharedLedgerTestSupport.withLedger { @MainActor environment in
            // Given
            let seed = OrderEditSeed.New(campaignName: nil)
            let handle = await OrderEditStoreTestSupport.openForm(seed, in: environment)
            let host = handle.host

            // When
            host.send(Intent.PickerOpened(picker: .CATEGORY))
            submit(OrderEditOptionDraft(kind: .category, name: "美妝"), to: host)
            await host.waitUntil { $0.editor?.form.categories == ["美妝"] }
            let afterCategory = host.viewState
            host.send(Intent.PickerOpened(picker: .ORDER_SOURCE))
            submit(OrderEditOptionDraft(kind: .orderSource, name: "IG"), to: host)
            await host.waitUntil { $0.editor?.form.orderSource == "IG" }
            let afterOrderSource = host.viewState
            host.send(Intent.PickerOpened(picker: .RECONCILIATION_STATUS))
            submit(OrderEditOptionDraft(kind: .reconciliationStatus, name: "待對帳"), to: host)
            await host.waitUntil { $0.editor?.form.reconciliationStatus == "待對帳" }
            let afterReconciliationStatus = host.viewState

            // Then
            let catalog = await SharedLookupTestAccess(environment: environment).service
                .fetchCatalog().catalog
            let states = [afterCategory, afterOrderSource, afterReconciliationStatus]
            let openStates = states.filter { $0.addOption != nil || $0.presentedPicker != nil }
            #expect(openStates.isEmpty)
            #expect(catalog.categories == ["美妝"])
            #expect(catalog.orderSources == ["IG"])
            #expect(catalog.reconciliationStatuses == ["待對帳"])
            #expect(handle.close().isEmpty)
        }
    }

    /// 驗證新增無卡付款方式後選起，目前的訂單來源接受它，表單改為顯示無卡欄位
    ///
    /// - Throws: 建立資料庫、寫入主檔或關閉資料庫失敗時丟出錯誤
    @Test("新增付款方式後選起，目前的訂單來源接受它")
    func submissionIntents_無卡付款方式_選起並連到訂單來源() async throws {
        try await SharedLedgerTestSupport.withLedger { @MainActor environment in
            // Given
            let lookupService = SharedLookupTestAccess(environment: environment).service
            _ = try await lookupService.addItem(
                .orderSource,
                LookupItemAddition(name: "IG", flags: .none)
            )
            let seed = OrderEditSeed.New(campaignName: nil)
            let handle = await OrderEditStoreTestSupport.openForm(seed, in: environment)
            let host = handle.host
            host.send(Intent.OrderSourceSelected(name: "IG"))
            host.send(Intent.PickerOpened(picker: .PAYMENT_METHOD))
            let isPickerOpen = host.viewState.presentedPicker == .paymentMethod

            // When
            submit(
                OrderEditOptionDraft(kind: .paymentMethod, name: "無卡分期", isCardless: true),
                to: host
            )
            await host.waitUntil { $0.editor?.form.paymentMethod == "無卡分期" }

            // Then
            let catalog = await lookupService.fetchCatalog().catalog
            let editor = host.viewState.editor
            #expect(isPickerOpen)
            #expect(host.viewState.addOption == nil)
            #expect(editor?.options.paymentMethods == ["無卡分期"])
            #expect(editor?.flags.isCardless == true)
            #expect(
                catalog.paymentMethods == [
                    PaymentMethodInfo(name: "無卡分期", isCardless: true, isBankTransfer: false),
                ]
            )
            #expect(
                catalog.orderSourceInfos.map(\.acceptedPaymentMethods)
                    == [[AcceptedPaymentMethod(paymentMethodName: "無卡分期", fees: [])]]
            )
            #expect(handle.close().isEmpty)
        }
    }

    /// 驗證匯款付款方式的分類一併寫入主檔
    ///
    /// - Throws: 建立資料庫、寫入主檔或關閉資料庫失敗時丟出錯誤
    @Test("新增匯款付款方式時寫入分類")
    func submissionIntents_匯款付款方式_寫入分類() async throws {
        try await SharedLedgerTestSupport.withLedger { @MainActor environment in
            // Given
            let lookupService = SharedLookupTestAccess(environment: environment).service
            _ = try await lookupService.addItem(
                .orderSource,
                LookupItemAddition(name: "IG", flags: .none)
            )
            let seed = OrderEditSeed.New(campaignName: nil)
            let handle = await OrderEditStoreTestSupport.openForm(seed, in: environment)
            handle.host.send(Intent.OrderSourceSelected(name: "IG"))

            // When
            submit(
                OrderEditOptionDraft(kind: .paymentMethod, name: "銀行匯款", isBankTransfer: true),
                to: handle.host
            )
            await handle.host.waitUntil { $0.editor?.form.paymentMethod == "銀行匯款" }

            // Then
            let catalog = await lookupService.fetchCatalog().catalog
            #expect(handle.host.viewState.editor?.flags.showsReconciliationStatus == true)
            #expect(
                catalog.paymentMethods == [
                    PaymentMethodInfo(name: "銀行匯款", isCardless: false, isBankTransfer: true),
                ]
            )
            #expect(handle.close().isEmpty)
        }
    }

    /// 驗證新增失敗時說明原因，看過說明後放棄這次新增，表單維持原樣並可以再新增
    ///
    /// - Throws: 建立或關閉資料庫失敗時丟出錯誤
    /// - Note: 還沒接上寫回掛勾時，共用資料庫的寫入都會失敗
    @Test("新增失敗時說明原因，放棄後回到表單")
    func submissionIntents_寫入失敗_說明原因並可以放棄() async throws {
        try await SharedLedgerTestSupport.withLedger(
            requiresWriteBack: true
        ) { @MainActor environment in
            // Given
            let seed = OrderEditSeed.New(campaignName: nil)
            let handle = await OrderEditStoreTestSupport.openForm(seed, in: environment)
            let host = handle.host

            // When
            submit(OrderEditOptionDraft(kind: .category, name: "美妝"), to: host)
            let submitting = host.viewState
            await host.waitUntil { $0.addOptionFailureMessage != nil }
            let failed = host.viewState
            host.send(Intent.AddOptionCancelled.shared)
            host.send(Intent.AddOptionDiscardConfirmed.shared)

            // Then
            #expect(submitting.addOption == OrderEditAddOption(kind: .category, hasFailed: false))
            #expect(submitting.addOptionFailureMessage == nil)
            #expect(failed.addOption == OrderEditAddOption(kind: .category, hasFailed: true))
            #expect(failed.isPresentingModal)
            #expect(host.viewState.addOption == nil)
            #expect(host.viewState.editor?.form.categories == [])
            #expect(host.viewState.editor?.flags.isDirty == false)
            #expect(handle.close().isEmpty)
        }
    }
}

// MARK: - Nested Types

private extension OrderEditOptionDraftTests {

    /// 送給共用 Store 的意圖
    typealias Intent = SharedPresentation.orderedit.OrderEditIntent

    /// 開啟表單的方式
    typealias OrderEditSeed = SharedPresentation.orderedit.OrderEditSeed
}

// MARK: - Private Method

private extension OrderEditOptionDraftTests {

    /// 和畫面一樣，依序送出新增選項的全部意圖
    ///
    /// - Parameters:
    ///   - draft: 填好的選項
    ///   - host: 可以編輯的表單
    func submit(_ draft: OrderEditOptionDraft, to host: OrderEditStoreFactory.Host) {
        for intent in draft.submissionIntents {
            host.send(intent)
        }
    }
}
