//
//  LookupManagementPresentations.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/11/2.
//

import BuyLedgerSharedPresentation
import SwiftUI

/// 商品類別與對帳狀態管理的表單與提示，由 `MoreView` 的分欄層掛載
///
/// - Note: 掛在分欄層而非詳情欄內，因為詳情欄內的呈現在分欄收合或展開時會被系統重新呈現，確認框與表單狀態會失效
struct LookupManagementPresentations: View {

    // MARK: - Properties

    /// 主檔種類，決定表單的標題與說明文字
    let kind: LookupManagedKind

    /// 主檔管理共用 Store 的宿主，提供表單、確認框與通知的狀態
    let host: LookupManagementStoreFactory.Host

    /// 把使用者的操作交給主檔管理的共用 Store
    let send: @MainActor (
        _ intent: any SharedPresentation.lookups.management.LookupManagementIntent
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
            LookupManagementFormSheet(
                kind: kind,
                host: host,
                presentedForm: form,
                onAction: { send(intent(for: $0)) }
            )
        }
    }
}

// MARK: - Nested Types

extension LookupManagementPresentations {

    /// 這個畫面送給共用 Store 的意圖
    typealias LookupManagementIntent
        = SharedPresentation.lookups.management.LookupManagementIntent
}

// MARK: - Internal Method

extension LookupManagementPresentations {

    /// 把主檔管理共有的操作轉成這個畫面的意圖
    ///
    /// - Parameter action: 使用者對表單與提示的操作
    /// - Returns: 對應的意圖
    func intent(for action: LookupManagementAction) -> any LookupManagementIntent {
        switch action {
        case .formCancelTapped:
            return LookupManagementIntent.CancelTapped.shared

        case .formSaveTapped:
            return LookupManagementIntent.SaveTapped.shared

        case .discardConfirmed:
            return LookupManagementIntent.DiscardConfirmed.shared

        case .discardCancelled:
            return LookupManagementIntent.DiscardCancelled.shared

        case .deletionConfirmed:
            return LookupManagementIntent.DeleteConfirmed.shared

        case .deletionCancelled:
            return LookupManagementIntent.DeleteCancelled.shared

        case .noticeDismissed:
            return LookupManagementIntent.NoticeDismissed.shared
        }
    }
}

// MARK: - Preview

#if DEBUG

#Preview("商品類別管理的刪除確認") {
    LookupManagementPresentations(
        kind: .category,
        host: LookupManagementStoreFactory.Handle(
            fixed: .makeSample(deletionCandidate: "服飾")
        ).host,
        send: { _ in }
    )
}

#endif
