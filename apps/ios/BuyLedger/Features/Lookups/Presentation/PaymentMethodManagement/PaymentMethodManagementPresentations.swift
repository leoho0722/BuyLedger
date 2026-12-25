//
//  PaymentMethodManagementPresentations.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/11/17.
//

import BuyLedgerSharedPresentation
import SwiftUI

/// 付款方式管理的表單與提示，由 `MoreView` 的分欄層掛載
///
/// - Note: 掛在分欄層而非詳情欄內，因為詳情欄內的呈現在分欄收合或展開時會被系統重新呈現，確認框與表單狀態會失效
struct PaymentMethodManagementPresentations: View {

    // MARK: - Properties

    /// 付款方式管理共用 Store 的宿主，提供表單、確認框與通知的狀態
    let host: PaymentMethodManagementStoreFactory.Host

    /// 把使用者的操作交給付款方式管理的共用 Store
    let send: @MainActor (
        _ intent: any SharedPresentation.lookups.paymentmethods.PaymentMethodManagementIntent
    ) -> Void

    // MARK: - Body

    /// 不佔版面的宿主，只承載表單與提示的呈現；更正確認由表單 sheet 呈現
    var body: some View {
        LookupPresentationHost(
            form: host.viewState.form,
            deletionCandidate: host.viewState.deletionCandidate,
            noticeMessage: host.viewState.notice?.message,
            onAction: { send(intent(for: $0)) }
        ) { form in
            PaymentMethodManagementFormSheet(host: host, presentedForm: form, send: send)
        }
    }
}

// MARK: - Nested Types

extension PaymentMethodManagementPresentations {

    /// 這個畫面送給共用 Store 的意圖
    typealias PaymentMethodManagementIntent
        = SharedPresentation.lookups.paymentmethods.PaymentMethodManagementIntent
}

// MARK: - Internal Method

extension PaymentMethodManagementPresentations {

    /// 把主檔管理共有的操作轉成付款方式管理的意圖
    ///
    /// - Parameter action: 使用者對表單與提示的操作
    /// - Returns: 對應的意圖
    func intent(for action: LookupManagementAction) -> any PaymentMethodManagementIntent {
        switch action {
        case .formCancelTapped:
            return PaymentMethodManagementIntent.CancelTapped.shared

        case .formSaveTapped:
            return PaymentMethodManagementIntent.SaveTapped.shared

        case .discardConfirmed:
            return PaymentMethodManagementIntent.DiscardConfirmed.shared

        case .discardCancelled:
            return PaymentMethodManagementIntent.DiscardCancelled.shared

        case .deletionConfirmed:
            return PaymentMethodManagementIntent.DeleteConfirmed.shared

        case .deletionCancelled:
            return PaymentMethodManagementIntent.DeleteCancelled.shared

        case .noticeDismissed:
            return PaymentMethodManagementIntent.NoticeDismissed.shared
        }
    }
}

// MARK: - Preview

#if DEBUG

#Preview("付款方式管理的刪除確認") {
    PaymentMethodManagementPresentations(
        host: PaymentMethodManagementStoreFactory.Handle(
            fixed: .makeSample(deletionCandidate: "信用卡")
        ).host,
        send: { _ in }
    )
}

#endif
