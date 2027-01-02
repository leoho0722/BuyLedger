//
//  CampaignAlertModifier.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedPresentation
import SwiftUI

/// 呈現開團的確認框與通知，並把使用者的選擇交回來源的共用 Store
///
/// 三種 alert 各用一個修飾器：關閉一個的同時換成另一個時，共用同一個呈現狀態會讓後者不出現
private struct CampaignAlertModifier: ViewModifier {

    // MARK: - Properties

    /// 這一刻要呈現的內容
    let plan: CampaignAlertPlan

    /// 把使用者的選擇交給清單的共用 Store
    let sendToList: SendToList

    /// 把使用者的選擇交給詳情的共用 Store；沒有開啟詳情時為 `nil`
    let sendToDetail: SendToDetail?

    // MARK: - Body

    /// 掛上確認框、詳情的通知與清單的通知
    ///
    /// - Parameter content: 目前最上層的畫面
    /// - Returns: 會呈現確認框與通知的畫面
    func body(content: Content) -> some View {
        content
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
                title(plan.listNotice?.title),
                isPresented: isListNoticePresented,
                presenting: plan.listNotice
            ) {
                listNoticeButtons(for: $0)
            } message: {
                Text($0.message)
            }
    }
}

// MARK: - Private Views

private extension CampaignAlertModifier {

    /// 確認框的執行與取消按鈕
    ///
    /// - Parameter confirmation: 要使用者確認的操作
    /// - Returns: 確認框的按鈕
    @ViewBuilder
    func confirmationButtons(for confirmation: CampaignConfirmation) -> some View {
        Button(role: confirmation.isDestructive ? .destructive : nil) {
            accept(confirmation)
        } label: {
            Text(confirmation.confirmTitle)
        }

        Button("common.action.cancel", role: .cancel) {}
    }

    /// 清單通知的按鈕；可以自行解決時附上前往系統設定
    ///
    /// - Parameter notice: 要告知使用者的事
    /// - Returns: 清單通知的按鈕
    @ViewBuilder
    func listNoticeButtons(for notice: CampaignNotice) -> some View {
        if notice.offersSettings {
            Button("orders.general.label.openSettings") {
                sendToList(CampaignListIntent.OpenSettingsTapped.shared)
            }
        }

        acknowledgeButton
    }

    /// 關閉通知的按鈕
    var acknowledgeButton: some View {
        Button("orders.merge.label.ok", role: .cancel) {}
    }
}

// MARK: - Nested Types

private extension CampaignAlertModifier {

    /// 清單收到的意圖
    typealias CampaignListIntent = SharedPresentation.campaigns.CampaignListIntent

    /// 詳情收到的意圖
    typealias CampaignDetailIntent = SharedPresentation.campaigns.CampaignDetailIntent

    /// 把意圖交給清單的共用 Store
    typealias SendToList = @MainActor (_ intent: any CampaignListIntent) -> Void

    /// 把意圖交給詳情的共用 Store
    typealias SendToDetail = @MainActor (_ intent: any CampaignDetailIntent) -> Void
}

// MARK: - Private Method

private extension CampaignAlertModifier {

    /// 確認框的呈現綁定；關閉時送出取消，已經執行時 Store 沒有等待確認的操作，不會有影響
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

    /// 詳情通知的呈現綁定；關閉時告知詳情的 Store
    var isDetailNoticePresented: Binding<Bool> {
        Binding {
            plan.detailNotice != nil
        } set: { isPresented in
            guard !isPresented else {
                return
            }
            sendToDetail?(CampaignDetailIntent.NoticeDismissed.shared)
        }
    }

    /// 清單通知的呈現綁定；關閉時告知清單的 Store
    var isListNoticePresented: Binding<Bool> {
        Binding {
            plan.listNotice != nil
        } set: { isPresented in
            guard !isPresented else {
                return
            }
            sendToList(CampaignListIntent.NoticeDismissed.shared)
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

    /// 執行使用者確認的操作
    ///
    /// - Parameter confirmation: 使用者確認的操作
    func accept(_ confirmation: CampaignConfirmation) {
        switch confirmation.kind {
        case .listDeletion:
            sendToList(CampaignListIntent.DeleteConfirmed.shared)

        case .detailDeletion, .settlement:
            sendToDetail?(CampaignDetailIntent.ConfirmationAccepted.shared)
        }
    }

    /// 取消等待確認的操作
    ///
    /// - Parameter confirmation: 使用者取消的操作
    func cancel(_ confirmation: CampaignConfirmation) {
        switch confirmation.kind {
        case .listDeletion:
            sendToList(CampaignListIntent.DeleteCancelled.shared)

        case .detailDeletion, .settlement:
            sendToDetail?(CampaignDetailIntent.ConfirmationCancelled.shared)
        }
    }
}

// MARK: - View Extension

extension View {

    /// 呈現開團的確認框與通知，只掛在目前最上層的畫面
    ///
    /// - Parameters:
    ///   - plan: 這一刻要呈現的內容；不是最上層時傳 `.empty`
    ///   - sendToList: 把使用者的選擇交給清單的共用 Store
    ///   - sendToDetail: 把使用者的選擇交給詳情的共用 Store；沒有開啟詳情時為 `nil`
    /// - Returns: 會呈現確認框與通知的畫面
    func campaignAlerts(
        _ plan: CampaignAlertPlan,
        sendToList: @escaping @MainActor (
            _ intent: any SharedPresentation.campaigns.CampaignListIntent
        ) -> Void,
        sendToDetail: (
            @MainActor (_ intent: any SharedPresentation.campaigns.CampaignDetailIntent) -> Void
        )? = nil
    ) -> some View {
        modifier(
            CampaignAlertModifier(plan: plan, sendToList: sendToList, sendToDetail: sendToDetail)
        )
    }
}
