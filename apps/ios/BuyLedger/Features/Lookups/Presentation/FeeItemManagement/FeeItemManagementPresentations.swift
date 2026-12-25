//
//  FeeItemManagementPresentations.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/11/18.
//

import BuyLedgerSharedPresentation
import SwiftUI

/// 費用項目管理的表單與提示，由 `MoreView` 的分欄層掛載
///
/// - Note: 掛在分欄層而非詳情欄內，因為詳情欄內的呈現在分欄收合或展開時會被系統重新呈現，確認框與表單狀態會失效
struct FeeItemManagementPresentations: View {

    // MARK: - Properties

    /// 費用項目管理共用 Store 的宿主，提供表單、確認框與通知的狀態
    let host: FeeItemManagementStoreFactory.Host

    /// 把使用者的操作交給費用項目管理的共用 Store
    let send: @MainActor (
        _ intent: any SharedPresentation.lookups.feeitems.FeeItemManagementIntent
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
            // 新增與編輯共用同一份表單
            FeeItemEditFormSheet(host: host, presentedForm: form, send: send)
        }
    }
}

// MARK: - Nested Types

extension FeeItemManagementPresentations {

    /// 這個畫面送給共用 Store 的意圖
    typealias FeeItemManagementIntent
        = SharedPresentation.lookups.feeitems.FeeItemManagementIntent
}

// MARK: - Internal Method

extension FeeItemManagementPresentations {

    /// 把主檔管理共有的操作轉成費用項目管理的意圖
    ///
    /// - Parameter action: 使用者對表單與提示的操作
    /// - Returns: 對應的意圖
    func intent(for action: LookupManagementAction) -> any FeeItemManagementIntent {
        switch action {
        case .formCancelTapped:
            return FeeItemManagementIntent.CancelButtonTapped.shared

        case .formSaveTapped:
            return FeeItemManagementIntent.SaveButtonTapped.shared

        case .discardConfirmed:
            return FeeItemManagementIntent.DiscardConfirmed.shared

        case .discardCancelled:
            return FeeItemManagementIntent.DiscardCancelled.shared

        case .deletionConfirmed:
            return FeeItemManagementIntent.DeletionConfirmed.shared

        case .deletionCancelled:
            return FeeItemManagementIntent.DeletionCancelled.shared

        case .noticeDismissed:
            return FeeItemManagementIntent.NoticeDismissed.shared
        }
    }
}

// MARK: - Preview

#if DEBUG

#Preview("費用項目管理的刪除確認") {
    FeeItemManagementPresentations(
        host: FeeItemManagementStoreFactory.Handle(
            fixed: .makeSample(deletionCandidate: "平台手續費")
        ).host,
        send: { _ in }
    )
}

#endif
