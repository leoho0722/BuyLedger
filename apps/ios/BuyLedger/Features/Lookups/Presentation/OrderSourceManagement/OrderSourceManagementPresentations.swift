//
//  OrderSourceManagementPresentations.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/11/18.
//

import BuyLedgerSharedPresentation
import SwiftUI

/// 訂單來源管理的表單與提示，由 `MoreView` 的分欄層掛載
///
/// - Note: 掛在分欄層而非詳情欄內，因為詳情欄內的呈現在分欄收合或展開時會被系統重新呈現，確認框與表單狀態會失效
struct OrderSourceManagementPresentations: View {

    // MARK: - Properties

    /// 訂單來源管理共用 Store 的宿主，提供表單、確認框與通知的狀態
    let host: OrderSourceManagementStoreFactory.Host

    /// 把使用者的操作交給訂單來源管理的共用 Store
    let send: @MainActor (
        _ intent: any SharedPresentation.lookups.ordersources.OrderSourceManagementIntent
    ) -> Void

    // MARK: - Body

    /// 不佔版面的宿主，只承載表單與提示的呈現
    var body: some View {
        LookupPresentationHost(
            form: host.viewState.form,
            deletionCandidate: host.viewState.deletionCandidate,
            noticeMessage: host.viewState.notice?.message,
            onAction: { send(intent(for: $0)) }
        ) { form in
            formSheet(form)
        }
    }
}

// MARK: - Private Views

private extension OrderSourceManagementPresentations {

    /// 新增或編輯訂單來源的表單 sheet
    ///
    /// - Parameter form: 開啟中的表單
    /// - Returns: 對應的表單 sheet
    @ViewBuilder
    func formSheet(_ form: OrderSourceManagementViewState.Form) -> some View {
        switch form {
        case .addition(let form):
            OrderSourceAddFormSheet(host: host, presentedForm: form, send: send)

        case .editing(let form):
            OrderSourceEditFormSheet(host: host, presentedForm: form, send: send)
        }
    }
}

// MARK: - Nested Types

extension OrderSourceManagementPresentations {

    /// 這個畫面送給共用 Store 的意圖
    typealias OrderSourceManagementIntent
        = SharedPresentation.lookups.ordersources.OrderSourceManagementIntent
}

// MARK: - Internal Method

extension OrderSourceManagementPresentations {

    /// 把主檔管理共有的操作轉成訂單來源管理的意圖
    ///
    /// - Parameter action: 使用者對表單與提示的操作
    /// - Returns: 對應的意圖
    func intent(for action: LookupManagementAction) -> any OrderSourceManagementIntent {
        switch action {
        case .formCancelTapped:
            return OrderSourceManagementIntent.CancelButtonTapped.shared

        case .formSaveTapped:
            return OrderSourceManagementIntent.SaveButtonTapped.shared

        case .discardConfirmed:
            return OrderSourceManagementIntent.DiscardConfirmed.shared

        case .discardCancelled:
            return OrderSourceManagementIntent.DiscardCancelled.shared

        case .deletionConfirmed:
            return OrderSourceManagementIntent.DeletionConfirmed.shared

        case .deletionCancelled:
            return OrderSourceManagementIntent.DeletionCancelled.shared

        case .noticeDismissed:
            return OrderSourceManagementIntent.NoticeDismissed.shared
        }
    }
}

// MARK: - Preview

#if DEBUG

#Preview("訂單來源管理的刪除確認") {
    OrderSourceManagementPresentations(
        host: OrderSourceManagementStoreFactory.Handle(
            fixed: .makeSample(deletionCandidate: "蝦皮")
        ).host,
        send: { _ in }
    )
}

#endif
