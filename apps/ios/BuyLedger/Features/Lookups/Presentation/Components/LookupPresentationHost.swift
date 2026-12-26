//
//  LookupPresentationHost.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import SwiftUI

/// 不佔版面的宿主，呈現主檔管理的表單、刪除確認與失敗通知；狀態都由共用 Store 持有
///
/// - Note: 由 `MoreView` 的分欄層掛載：詳情欄內的呈現在分欄收合或展開時會被系統重新呈現
struct LookupPresentationHost<Form: Identifiable & Sendable, FormSheet: View>: View {

    // MARK: - Properties

    /// 表單 sheet 是否還在畫面上，包含關閉動畫期間
    ///
    /// - Note: 只決定通知何時呈現；關閉動畫期間呈現的 alert 會被系統丟棄
    @State private var isFormSheetVisible = false

    /// 開啟中的表單；沒有時為 `nil`
    let form: Form?

    /// 正在確認刪除的項目名稱；沒有時為 `nil`
    let deletionCandidate: String?

    /// 失敗通知的內文；沒有時為 `nil`，表單開著時也可能有值
    let noticeMessage: LocalizedStringResource?

    /// 使用者對表單與提示的操作
    let onAction: @MainActor (_ action: LookupManagementAction) -> Void

    /// 依表單建立 sheet 的內容
    @ViewBuilder let formSheet: (_ form: Form) -> FormSheet

    // MARK: - Body

    /// 表單 sheet、刪除確認與失敗通知；兩個 alert 分開呈現，刪除失敗的通知才能接在確認之後
    var body: some View {
        Color.clear
            .frame(width: 0, height: 0)
            .accessibilityHidden(true)
            .allowsHitTesting(false)
            .sheet(
                item: presentedForm,
                onDismiss: {
                    isFormSheetVisible = false
                }
            ) { form in
                formSheet(form)
                    .onAppear {
                        isFormSheetVisible = true
                    }
            }
            .alert(
                "orders.detail.label.deleteItem",
                isPresented: isDeletionConfirmationPresented,
                presenting: deletionCandidate
            ) { _ in
                deletionButtons
            } message: { name in
                Text(
                    LocalizedStringResource(
                        "orders.lookup.message.deleteUndoneNotice",
                        defaultValue: "\(name)"
                    )
                )
            }
            .alert(
                "orders.list.label.operationFailed",
                isPresented: isNoticePresented,
                presenting: noticeMessage
            ) { _ in
                Button("orders.merge.label.ok", role: .cancel) {}
            } message: { message in
                Text(message)
            }
    }
}

// MARK: - Private Views

private extension LookupPresentationHost {

    /// 確認刪除與取消的按鈕
    @ViewBuilder
    var deletionButtons: some View {
        Button("common.action.button.delete", role: .destructive) {
            onAction(.deletionConfirmed)
        }

        Button("common.action.cancel", role: .cancel) {
            onAction(.deletionCancelled)
        }
    }
}

// MARK: - Private Method

private extension LookupPresentationHost {

    /// 表單 sheet 的綁定，使用者以手勢關閉時等同取消，能不能關閉由 Store 決定
    var presentedForm: Binding<Form?> {
        Binding {
            form
        } set: { newValue in
            guard newValue == nil, form != nil else {
                return
            }
            onAction(.formCancelTapped)
        }
    }

    /// 刪除確認的綁定；alert 只能以按鈕關閉，結果由按鈕送出
    var isDeletionConfirmationPresented: Binding<Bool> {
        Binding {
            deletionCandidate != nil
        } set: { _ in
        }
    }

    /// 失敗通知的綁定，沒有表單與刪除確認時才呈現
    var isNoticePresented: Binding<Bool> {
        Binding {
            noticeMessage != nil
                && form == nil
                && deletionCandidate == nil
                && !isFormSheetVisible
        } set: { isPresented in
            guard !isPresented, noticeMessage != nil else {
                return
            }
            onAction(.noticeDismissed)
        }
    }
}

// MARK: - Preview

#Preview("主檔管理的刪除確認") {
    LookupPresentationHost(
        form: nil,
        deletionCandidate: "服飾",
        noticeMessage: nil,
        onAction: { _ in }
    ) { (_: LookupManagementViewState.Form) in
        EmptyView()
    }
}
