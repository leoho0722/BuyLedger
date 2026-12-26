//
//  LookupPresentationIntentTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedPresentation
import Testing

@testable import BuyLedger

/// 四個主檔管理頁把表單與提示的操作轉成意圖的單元測試
@MainActor
struct LookupPresentationIntentTests {

    /// 驗證商品類別與對帳狀態管理頁的每個操作各送出自己的意圖，按取消不會刪除
    @Test("商品類別與對帳狀態管理頁的操作各送出自己的意圖")
    func intent_商品類別與對帳狀態管理頁的操作_轉成對應的意圖() {
        // Given
        typealias Intent = LookupManagementPresentations.LookupManagementIntent
        let presentations = LookupManagementPresentations(
            kind: .category,
            host: LookupManagementStoreFactory.Handle(fixed: .makeSample()).host,
            send: { _ in }
        )

        // When / Then
        #expect(presentations.intent(for: .formCancelTapped) is Intent.CancelTapped)
        #expect(presentations.intent(for: .formSaveTapped) is Intent.SaveTapped)
        #expect(presentations.intent(for: .discardConfirmed) is Intent.DiscardConfirmed)
        #expect(presentations.intent(for: .discardCancelled) is Intent.DiscardCancelled)
        #expect(presentations.intent(for: .deletionConfirmed) is Intent.DeleteConfirmed)
        #expect(presentations.intent(for: .deletionCancelled) is Intent.DeleteCancelled)
        #expect(presentations.intent(for: .noticeDismissed) is Intent.NoticeDismissed)
    }

    /// 驗證訂單來源管理頁的每個操作各送出自己的意圖，按取消不會刪除
    @Test("訂單來源管理頁的操作各送出自己的意圖")
    func intent_訂單來源管理頁的操作_轉成對應的意圖() {
        // Given
        typealias Intent = OrderSourceManagementPresentations.OrderSourceManagementIntent
        let presentations = OrderSourceManagementPresentations(
            host: OrderSourceManagementStoreFactory.Handle(fixed: .makeSample()).host,
            send: { _ in }
        )

        // When / Then
        #expect(presentations.intent(for: .formCancelTapped) is Intent.CancelButtonTapped)
        #expect(presentations.intent(for: .formSaveTapped) is Intent.SaveButtonTapped)
        #expect(presentations.intent(for: .discardConfirmed) is Intent.DiscardConfirmed)
        #expect(presentations.intent(for: .discardCancelled) is Intent.DiscardCancelled)
        #expect(presentations.intent(for: .deletionConfirmed) is Intent.DeletionConfirmed)
        #expect(presentations.intent(for: .deletionCancelled) is Intent.DeletionCancelled)
        #expect(presentations.intent(for: .noticeDismissed) is Intent.NoticeDismissed)
    }

    /// 驗證付款方式管理頁的每個操作各送出自己的意圖，按取消不會刪除
    @Test("付款方式管理頁的操作各送出自己的意圖")
    func intent_付款方式管理頁的操作_轉成對應的意圖() {
        // Given
        typealias Intent = PaymentMethodManagementPresentations.PaymentMethodManagementIntent
        let presentations = PaymentMethodManagementPresentations(
            host: PaymentMethodManagementStoreFactory.Handle(fixed: .makeSample()).host,
            send: { _ in }
        )

        // When / Then
        #expect(presentations.intent(for: .formCancelTapped) is Intent.CancelTapped)
        #expect(presentations.intent(for: .formSaveTapped) is Intent.SaveTapped)
        #expect(presentations.intent(for: .discardConfirmed) is Intent.DiscardConfirmed)
        #expect(presentations.intent(for: .discardCancelled) is Intent.DiscardCancelled)
        #expect(presentations.intent(for: .deletionConfirmed) is Intent.DeleteConfirmed)
        #expect(presentations.intent(for: .deletionCancelled) is Intent.DeleteCancelled)
        #expect(presentations.intent(for: .noticeDismissed) is Intent.NoticeDismissed)
    }

    /// 驗證費用項目管理頁的每個操作各送出自己的意圖，按取消不會刪除
    @Test("費用項目管理頁的操作各送出自己的意圖")
    func intent_費用項目管理頁的操作_轉成對應的意圖() {
        // Given
        typealias Intent = FeeItemManagementPresentations.FeeItemManagementIntent
        let presentations = FeeItemManagementPresentations(
            host: FeeItemManagementStoreFactory.Handle(fixed: .makeSample()).host,
            send: { _ in }
        )

        // When / Then
        #expect(presentations.intent(for: .formCancelTapped) is Intent.CancelButtonTapped)
        #expect(presentations.intent(for: .formSaveTapped) is Intent.SaveButtonTapped)
        #expect(presentations.intent(for: .discardConfirmed) is Intent.DiscardConfirmed)
        #expect(presentations.intent(for: .discardCancelled) is Intent.DiscardCancelled)
        #expect(presentations.intent(for: .deletionConfirmed) is Intent.DeletionConfirmed)
        #expect(presentations.intent(for: .deletionCancelled) is Intent.DeletionCancelled)
        #expect(presentations.intent(for: .noticeDismissed) is Intent.NoticeDismissed)
    }
}
