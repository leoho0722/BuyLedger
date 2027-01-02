//
//  OrderDetailMenu.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/10/9.
//

import BuyLedgerSharedPresentation
import SwiftUI

/// 推入詳情與詳情欄共用的狀態、更多操作選單
struct OrderDetailMenu: View {

    // MARK: - Properties

    /// 此處顯示的操作選單
    let kind: Kind

    /// 決定操作選項的訂單內容
    let content: OrderDetailContent

    /// 是否正在變更狀態或刪除，期間不能再選狀態或刪除
    let isSaving: Bool

    /// 把使用者的操作交給訂單詳情的共用 Store
    let send: @MainActor (
        _ intent: any SharedPresentation.orderdetail.OrderDetailIntent
    ) -> Void

    // MARK: - Body

    /// 顯示對應分類的操作選單
    var body: some View {
        switch kind {
        case .status:
            statusMenu

        case .more:
            moreMenu
        }
    }
}

// MARK: - Private Views

private extension OrderDetailMenu {

    /// 將目前狀態標記勾號，選取時送出新的狀態
    var statusMenu: some View {
        Menu {
            ForEach(content.statusOptions) { status in
                Button {
                    send(OrderDetailIntent.StatusSelected(status: status.sharedOrderStatus))
                } label: {
                    if status == content.status {
                        Label(status.title, systemImage: "checkmark")
                    } else {
                        Text(status.title)
                    }
                }
                .disabled(isSaving)
            }
        } label: {
            Image(systemName: "arrow.triangle.2.circlepath")
        }
        .accessibilityLabel("orders.detail.label.updateStatus")
        .accessibilityIdentifier(BLAccessibilityID.Orders.detailStatusMenuButton)
    }

    /// 合併、編輯與刪除共用同一份操作內容
    var moreMenu: some View {
        Menu {
            if content.canMerge {
                Button {
                    send(OrderDetailIntent.MergeTapped.shared)
                } label: {
                    Label("orders.detail.label.mergeOrders", systemImage: "arrow.triangle.merge")
                }
                .accessibilityIdentifier(BLAccessibilityID.Orders.detailMergeButton)
            }

            Button {
                send(OrderDetailIntent.EditTapped.shared)
            } label: {
                Label("common.action.button.edit", systemImage: "pencil")
            }
            .accessibilityIdentifier(BLAccessibilityID.Orders.detailEditButton)

            Divider()

            Button(role: .destructive) {
                send(OrderDetailIntent.DeleteTapped.shared)
            } label: {
                Label("common.action.button.delete", systemImage: "trash")
            }
            .disabled(isSaving)
            .accessibilityIdentifier(BLAccessibilityID.Orders.detailDeleteButton)
        } label: {
            Image(systemName: "ellipsis.circle")
        }
        .accessibilityLabel("orders.detail.label.moreActions")
        .accessibilityIdentifier(BLAccessibilityID.Orders.detailMoreButton)
    }
}

// MARK: - Nested Types

extension OrderDetailMenu {

    /// 詳情選單的操作分類
    enum Kind {

        /// 更新訂單狀態
        case status

        /// 合併、編輯與刪除
        case more
    }
}

private extension OrderDetailMenu {

    /// 這個選單送給共用 Store 的意圖
    typealias OrderDetailIntent = SharedPresentation.orderdetail.OrderDetailIntent
}

// MARK: - Preview

#if DEBUG

#Preview("詳情選單") {
    OrderDetailMenu(kind: .more, content: .sample, isSaving: false, send: { _ in })
}

#endif
