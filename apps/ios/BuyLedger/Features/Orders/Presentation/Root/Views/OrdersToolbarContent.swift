//
//  OrdersToolbarContent.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/7/31.
//

import BuyLedgerSharedPresentation
import LeoKit
import SwiftUI

/// 訂單清單的多選工具列，供 compact 與 regular 版面共用
struct OrdersToolbarContent: ToolbarContent {

    // MARK: - Properties

    /// 訂單清單顯示的值
    let viewState: OrderListViewState

    /// 把使用者的操作交給訂單清單的共用 Store
    let send: @MainActor (_ intent: any SharedPresentation.orderlist.OrderListIntent) -> Void

    // MARK: - Body

    /// 顯示多選或一般模式的工具列
    var body: some ToolbarContent {
        if viewState.isSelecting {
            ToolbarItem(placement: .topBarLeading) {
                selectionButton
            }

            // 批次操作放在頂部，避免可拖曳視窗遮住 `bottomBar`
            // 選取筆數由導覽標題顯示
            ToolbarItemGroup(placement: .primaryAction) {
                batchStatusMenu

                selectionDoneButton
            }
        } else {
            ToolbarItem(placement: .topBarLeading) {
                orderCount
            }

            ToolbarItemGroup(placement: .primaryAction) {
                moreMenu

                newOrderButton
            }
        }
    }
}

// MARK: - Private Views

private extension OrdersToolbarContent {

    /// 切換為全選目前結果或清除選取
    var selectionButton: some View {
        Button(
            viewState.isAllSelected
                ? LocalizedStringResource("common.action.button.clear")
                : LocalizedStringResource("orders.list.label.selectAll")
        ) {
            if viewState.isAllSelected {
                send(OrderListIntent.SelectionCleared.shared)
            } else {
                send(OrderListIntent.SelectAllTapped.shared)
            }
        }
        .accessibilityIdentifier(BLAccessibilityID.Orders.selectAllButton)
    }

    /// 顯示批次狀態選項，未選取訂單時停用
    var batchStatusMenu: some View {
        Menu {
            // 「已合併」僅能由合併流程寫入，批次目標清單一律排除
            ForEach(viewState.batchTargetStatuses) { status in
                Button(status.title) {
                    send(OrderListIntent.BatchStatusPicked(status: status.sharedOrderStatus))
                }
            }
        } label: {
            Text("orders.general.label.changeStatus")
        }
        .disabled(viewState.selectedOrderIDs.isEmpty)
        .accessibilityIdentifier(BLAccessibilityID.Orders.batchStatusMenuButton)
    }

    /// 結束多選並返回一般瀏覽模式
    var selectionDoneButton: some View {
        Button("common.action.button.done") {
            send(OrderListIntent.SelectionModeToggled.shared)
        }
        .accessibilityIdentifier(BLAccessibilityID.Orders.selectionDoneButton)
    }

    /// 顯示目前篩選結果的訂單筆數
    var orderCount: some View {
        Text(verbatim: "\(viewState.itemCount)")
            .font(LKFont.subhead.weight(.medium))
            .monospacedDigit()
            .foregroundStyle(LKColor.textSecondary)
            .accessibilityIdentifier(BLAccessibilityID.Orders.orderCountLabel)
    }

    /// 顯示 AI 總結與多選模式入口
    var moreMenu: some View {
        Menu {
            aiSummaryButton

            selectionModeButton
        } label: {
            Image(systemName: "ellipsis.circle")
        }
        .accessibilityLabel("orders.detail.label.moreActions")
        .accessibilityIdentifier(BLAccessibilityID.Orders.batchMenuButton)
    }

    /// 建立目前篩選結果的 AI 總結，沒有結果時停用
    var aiSummaryButton: some View {
        Button {
            send(OrderListIntent.AiSummaryTapped.shared)
        } label: {
            Label("orders.list.label.aiSummary", systemImage: "sparkles")
        }
        .disabled(viewState.sections.isEmpty)
        .accessibilityIdentifier(BLAccessibilityID.Orders.aiSummaryButton)
    }

    /// 進入訂單多選模式，沒有訂單時停用
    var selectionModeButton: some View {
        Button {
            send(OrderListIntent.SelectionModeToggled.shared)
        } label: {
            Label("orders.list.label.selectOrders", systemImage: "checklist")
        }
        .disabled(!viewState.hasOrders)
        .accessibilityIdentifier(BLAccessibilityID.Orders.selectionModeButton)
    }

    /// 開啟新增訂單表單
    var newOrderButton: some View {
        Button {
            send(OrderListIntent.NewOrderTapped.shared)
        } label: {
            Image(systemName: "plus")
        }
        .accessibilityLabel("orders.edit.label.addOrder")
        .accessibilityIdentifier(BLAccessibilityID.Orders.addButton)
    }
}

// MARK: - Nested Types

private extension OrdersToolbarContent {

    /// 這個工具列送給共用 Store 的意圖
    typealias OrderListIntent = SharedPresentation.orderlist.OrderListIntent
}

// MARK: - Preview

#if DEBUG

#Preview("訂單工具列") {
    NavigationStack {
        Color.clear
            .toolbar {
                OrdersToolbarContent(viewState: .sample, send: { _ in })
            }
    }
}

#Preview("訂單多選工具列") {
    NavigationStack {
        Color.clear
            .toolbar {
                OrdersToolbarContent(
                    viewState: .makeSample(orders: LedgerOrder.sampleOrders, isSelecting: true),
                    send: { _ in }
                )
            }
    }
}

#endif
