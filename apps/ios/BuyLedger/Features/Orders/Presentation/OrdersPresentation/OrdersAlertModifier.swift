//
//  OrdersAlertModifier.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedPresentation
import SwiftUI

/// 呈現訂單分頁的確認框與通知，並把使用者的選擇交回來源的共用 Store
///
/// 每種 alert 各用一個修飾器：關閉一個的同時換成另一個時，共用同一個呈現狀態會讓後者不出現
private struct OrdersAlertModifier: ViewModifier {

    // MARK: - Properties

    /// 決定這一刻要呈現什麼的 Coordinator
    @Environment(OrdersCoordinator.self) private var coordinator

    /// 是否掛在詳情；確認框與通知只由目前可見的那一層呈現
    let isDetail: Bool

    // MARK: - Body

    /// 掛上確認框與三種來源的通知
    ///
    /// - Parameter content: 清單或詳情
    /// - Returns: 會呈現確認框與通知的畫面
    func body(content: Content) -> some View {
        let plan = self.plan
        return content
            .alert(
                title(plan.confirmation?.title),
                isPresented: isConfirmationPresented,
                presenting: plan.confirmation
            ) {
                confirmationButtons(for: $0)
            } message: {
                Text($0.message)
            }
            .alert(
                title(plan.detailNotice?.title),
                isPresented: isDetailNoticePresented,
                presenting: plan.detailNotice
            ) { _ in
                acknowledgeButton
            } message: {
                Text($0.message)
            }
            .alert(
                title(plan.closedDetailNotice?.title),
                isPresented: isClosedDetailNoticePresented,
                presenting: plan.closedDetailNotice
            ) { _ in
                acknowledgeButton
            } message: {
                Text($0.message)
            }
            .alert(
                title(plan.listNotice?.title),
                isPresented: isListNoticePresented,
                presenting: plan.listNotice
            ) { _ in
                acknowledgeButton
            } message: {
                Text($0.message)
            }
    }
}

// MARK: - Private Views

private extension OrdersAlertModifier {

    /// 確認框的執行與取消按鈕
    ///
    /// - Parameter confirmation: 要使用者決定的事
    /// - Returns: 確認框的按鈕
    @ViewBuilder
    func confirmationButtons(for confirmation: OrdersConfirmation) -> some View {
        switch confirmation {
        case .detailDeletion, .listDeletion:
            Button("common.action.button.delete", role: .destructive) {
                accept(confirmation)
            }

            Button("common.action.cancel", role: .cancel) {}

        case .aiSummaryDisabled:
            Button("common.action.label.close", role: .cancel) {}

            Button("orders.general.label.openSettings2") {
                accept(confirmation)
            }
        }
    }

    /// 關閉通知的按鈕
    var acknowledgeButton: some View {
        Button("orders.merge.label.ok", role: .cancel) {}
    }
}

// MARK: - Nested Types

private extension OrdersAlertModifier {

    /// 清單收到的意圖
    typealias OrderListIntent = SharedPresentation.orderlist.OrderListIntent

    /// 詳情收到的意圖
    typealias OrderDetailIntent = SharedPresentation.orderdetail.OrderDetailIntent
}

// MARK: - Private Method

private extension OrdersAlertModifier {

    /// 這一層要呈現的內容；不是目前可見的那一層時為空
    var plan: OrdersAlertPlan {
        guard isDetail == (coordinator.selectedOrderID != nil) else {
            return .empty
        }
        return coordinator.alertPlan
    }

    /// 確認框的呈現綁定；按下執行時 Store 已經沒有等待確認的操作，不會再送出取消
    var isConfirmationPresented: Binding<Bool> {
        Binding {
            plan.confirmation != nil
        } set: { isPresented in
            guard !isPresented, let confirmation = plan.confirmation else {
                return
            }
            cancel(confirmation)
        }
    }

    /// 目前詳情的通知的呈現綁定；關閉時告知詳情的 Store
    var isDetailNoticePresented: Binding<Bool> {
        Binding {
            plan.detailNotice != nil
        } set: { isPresented in
            guard !isPresented, plan.detailNotice != nil else {
                return
            }
            coordinator.sendToDetail(OrderDetailIntent.NoticeDismissed.shared)
        }
    }

    /// 已經關閉的詳情留下的通知的呈現綁定
    var isClosedDetailNoticePresented: Binding<Bool> {
        Binding {
            plan.closedDetailNotice != nil
        } set: { isPresented in
            guard !isPresented, plan.closedDetailNotice != nil else {
                return
            }
            coordinator.dismissClosedDetailNotice()
        }
    }

    /// 清單的通知的呈現綁定；關閉時告知清單的 Store
    var isListNoticePresented: Binding<Bool> {
        Binding {
            plan.listNotice != nil
        } set: { isPresented in
            guard !isPresented, plan.listNotice != nil else {
                return
            }
            coordinator.sendToList(OrderListIntent.NoticeDismissed.shared)
        }
    }

    /// alert 的標題；沒有內容時 alert 不會呈現，回傳空白
    ///
    /// - Parameter title: 目前內容的標題
    /// - Returns: 標題文字
    func title(_ title: LocalizedStringResource?) -> Text {
        guard let title else {
            return Text(verbatim: "")
        }
        return Text(title)
    }

    /// 執行使用者確認的事
    ///
    /// - Parameter confirmation: 使用者確認的事
    func accept(_ confirmation: OrdersConfirmation) {
        switch confirmation {
        case .listDeletion:
            coordinator.sendToList(OrderListIntent.DeleteConfirmed.shared)

        case .detailDeletion:
            coordinator.sendToDetail(OrderDetailIntent.DeletionConfirmed.shared)

        case .aiSummaryDisabled:
            coordinator.sendToList(OrderListIntent.AiSettingsTapped.shared)
        }
    }

    /// 取消等待使用者決定的事
    ///
    /// - Parameter confirmation: 使用者取消的事
    func cancel(_ confirmation: OrdersConfirmation) {
        switch confirmation {
        case .listDeletion:
            coordinator.sendToList(OrderListIntent.DeleteDismissed.shared)

        case .detailDeletion:
            coordinator.sendToDetail(OrderDetailIntent.DeletionDismissed.shared)

        case .aiSummaryDisabled:
            coordinator.sendToList(OrderListIntent.AiSummaryAlertDismissed.shared)
        }
    }
}

// MARK: - View Extension

extension View {

    /// 呈現訂單分頁的確認框與通知；清單與詳情各掛一次，只有目前可見的那一層會呈現
    ///
    /// - Parameter isDetail: 是否掛在詳情
    /// - Returns: 會呈現確認框與通知的畫面
    func ordersAlerts(isDetail: Bool) -> some View {
        modifier(OrdersAlertModifier(isDetail: isDetail))
    }
}
