//
//  LookupNameEditorSheet.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/7/20.
//

import LeoKit
import SwiftUI

/// 主檔項目的單欄名稱表單 sheet，草稿、焦點與捨棄確認由呼叫端的 `State` 持有
struct LookupNameEditorSheet<Problem: View>: View {

    // MARK: - Properties

    /// 關閉目前的表單
    @Environment(\.dismiss) private var dismiss

    /// 名稱欄位是否持有鍵盤焦點，與 `isNameFieldFocused` 同步
    @FocusState private var isNameFieldKeyboardFocused: Bool

    /// 名稱輸入草稿
    @Binding private var draftName: String

    /// 是否顯示「捨棄變更／繼續編輯」確認彈窗
    @Binding private var isDiscardConfirmationPresented: Bool

    /// 名稱欄位是否持有焦點，重新呈現時依此還原焦點
    @Binding private var isNameFieldFocused: Bool

    /// 草稿去除空白後是否可以送出
    private let canSubmit: Bool

    /// 送出之後由誰關閉表單
    private let closing: EditorSheetClosing

    /// 草稿是否有未儲存的變更
    ///
    /// - Note: 為 `true` 時阻擋下滑，並讓取消鍵改以彈窗確認
    private let isDirty: Bool

    /// 表單下方顯示的說明；`nil` 時不顯示
    private let message: LocalizedStringResource?

    /// 名稱欄位尚未輸入時顯示的提示
    private let namePlaceholder: LocalizedStringResource

    /// 取消鍵的處理
    ///
    /// - Note: 由呼叫端決定；`nil` 時由 `View` 依未儲存變更決定顯示捨棄確認或直接關閉
    private let onCancel: (() -> Void)?

    /// 捨棄確認選擇捨棄後的處理
    ///
    /// - Note: 由呼叫端決定；`nil` 時由 `View` 直接關閉
    private let onDiscardChanges: (() -> Void)?

    /// 使用者提交有效名稱時的回呼
    ///
    /// - Note: 名稱由呼叫端的 `State` 讀取
    private let onSubmit: () -> Void

    /// 名稱欄位下方說明沒有存成功原因的區段
    private let problem: Problem

    /// `problem` 正在說明的原因，出現時捲到那一列並朗讀；沒有時為 `nil`
    private let problemNotice: BLFormProblemNotice?

    /// 提交按鈕顯示的文字
    private let submitTitle: LocalizedStringResource

    /// 導覽列顯示的表單標題
    private let title: LocalizedStringResource

    // MARK: - Init

    /// 建立名稱輸入表單，草稿與焦點由呼叫端的 `State` 提供
    ///
    /// - Parameters:
    ///   - title: 導覽列顯示的表單標題
    ///   - message: 表單下方顯示的說明；`nil` 時不顯示
    ///   - namePlaceholder: 名稱欄位尚未輸入時顯示的提示
    ///   - submitTitle: 提交按鈕顯示的文字
    ///   - draftName: 名稱輸入草稿
    ///   - isNameFieldFocused: 名稱欄位是否持有焦點
    ///   - isDiscardConfirmationPresented: 是否顯示捨棄確認彈窗
    ///   - isDirty: 草稿是否有未儲存的變更
    ///   - canSubmit: 草稿去除空白後是否可以送出
    ///   - closing: 送出之後由誰關閉表單，預設由表單自己關閉
    ///   - onCancel: 取消鍵的處理；`nil` 時由 `View` 依未儲存變更決定顯示捨棄確認或直接關閉
    ///   - onDiscardChanges: 捨棄確認選擇捨棄後的處理；`nil` 時由 `View` 直接關閉
    ///   - problemNotice: `problem` 正在說明的原因，沒有時為 `nil`；沒有預設值，呼叫端才不會漏掉捲動與朗讀
    ///   - problem: 名稱欄位下方說明沒有存成功原因的區段，預設沒有內容
    ///   - onSubmit: 使用者提交時執行
    init(
        title: LocalizedStringResource,
        message: LocalizedStringResource?,
        namePlaceholder: LocalizedStringResource,
        submitTitle: LocalizedStringResource,
        draftName: Binding<String>,
        isNameFieldFocused: Binding<Bool>,
        isDiscardConfirmationPresented: Binding<Bool>,
        isDirty: Bool,
        canSubmit: Bool,
        closing: EditorSheetClosing = .onSubmit,
        onCancel: (() -> Void)? = nil,
        onDiscardChanges: (() -> Void)? = nil,
        problemNotice: BLFormProblemNotice?,
        @ViewBuilder problem: () -> Problem = { EmptyView() },
        onSubmit: @escaping () -> Void
    ) {
        self.title = title
        self.message = message
        self.namePlaceholder = namePlaceholder
        self.submitTitle = submitTitle
        self._draftName = draftName
        self._isNameFieldFocused = isNameFieldFocused
        self._isDiscardConfirmationPresented = isDiscardConfirmationPresented
        self.isDirty = isDirty
        self.canSubmit = canSubmit
        self.closing = closing
        self.onCancel = onCancel
        self.onDiscardChanges = onDiscardChanges
        self.problemNotice = problemNotice
        self.problem = problem()
        self.onSubmit = onSubmit
    }

    // MARK: - Body

    /// 名稱表單的畫面內容
    var body: some View {
        NavigationStack {
            formContent
        }
        // 單一欄位加一段說明，`.medium` 已足夠；保留 `.large` 供最大字級時展開
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        // 有未儲存變更時阻擋下滑關閉，避免草稿靜默遺失；取消鍵改以彈窗確認
        .interactiveDismissDisabled(isDirty || closing.isSaving)
        .alert("orders.list.label.discardChanges", isPresented: $isDiscardConfirmationPresented) {
            discardChangesButton

            continueEditingButton
        } message: {
            discardConfirmationMessage
        }
    }
}

// MARK: - Init

extension LookupNameEditorSheet where Problem == EmptyView {

    /// 以固定草稿建立名稱表單，供預覽與快照使用；草稿與原名稱相同，輸入與提交不會保存或送出
    ///
    /// - Parameters:
    ///   - title: 導覽列顯示的表單標題
    ///   - message: 表單下方顯示的說明；`nil` 時不顯示
    ///   - namePlaceholder: 名稱欄位尚未輸入時顯示的提示
    ///   - submitTitle: 提交按鈕顯示的文字
    ///   - initialName: 固定的名稱草稿，同時作為原名稱
    ///   - onSubmit: 提交時收到固定草稿名稱的回呼
    init(
        title: LocalizedStringResource,
        message: LocalizedStringResource?,
        namePlaceholder: LocalizedStringResource,
        submitTitle: LocalizedStringResource,
        initialName: String = "",
        onSubmit: @escaping (_ name: String) -> Void
    ) {
        self.init(
            title: title,
            message: message,
            namePlaceholder: namePlaceholder,
            submitTitle: submitTitle,
            draftName: .constant(initialName),
            isNameFieldFocused: .constant(false),
            isDiscardConfirmationPresented: .constant(false),
            isDirty: false,
            canSubmit: false,
            problemNotice: nil,
            onSubmit: {
                onSubmit(initialName)
            }
        )
    }
}

// MARK: - Private Views

private extension LookupNameEditorSheet {

    /// 表單內容：名稱欄位、說明與取消／儲存工具列
    @ViewBuilder
    var formContent: some View {
        Form {
            Section {
                BLTextField(namePlaceholder, text: $draftName, focus: $isNameFieldKeyboardFocused)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .textContentType(nil)
                    .accessibilityIdentifier(BLAccessibilityID.LookupManagement.nameField)
            } footer: {
                if let message {
                    Text(message)
                        .font(LKFont.footnote)
                        .foregroundStyle(LKColor.textSecondary)
                }
            }

            problem
        }
        .blReadableScrollContent(.form)
        .formStyle(.grouped)
        .scrollDismissesKeyboard(.interactively)
        .blFocusSync($isNameFieldFocused, with: $isNameFieldKeyboardFocused)
        .blFormProblemFeedback(problemNotice)
        .accessibilityIdentifier(BLAccessibilityID.LookupManagement.nameEditorRoot)
        .navigationTitle(Text(title))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("common.action.cancel") {
                    // 有外部處理時交給呼叫端，否則依未儲存變更決定顯示捨棄確認或直接關閉
                    if let onCancel {
                        onCancel()
                    } else if isDirty {
                        isDiscardConfirmationPresented = true
                    } else {
                        dismiss()
                    }
                }
                .accessibilityIdentifier(BLAccessibilityID.LookupManagement.nameCancelButton)
                .disabled(closing.isSaving)
            }

            ToolbarItem(placement: .confirmationAction) {
                Button {
                    onSubmit()
                    if closing == .onSubmit {
                        dismiss()
                    }
                } label: {
                    Image(systemName: "checkmark")
                }
                .buttonStyle(.borderedProminent)
                .accessibilityLabel(Text(submitTitle))
                .accessibilityIdentifier(BLAccessibilityID.LookupManagement.nameSubmitButton)
                .disabled(!canSubmit || closing.isSaving)
            }
        }
    }

    /// 捨棄未儲存內容的按鈕
    var discardChangesButton: some View {
        Button("orders.list.label.discardChanges", role: .destructive) {
            // 有外部處理時交給呼叫端，否則直接關閉表單
            if let onDiscardChanges {
                onDiscardChanges()
            } else {
                dismiss()
            }
        }
        .accessibilityIdentifier(BLAccessibilityID.LookupManagement.discardAlertDiscardButton)
    }

    /// 繼續編輯的按鈕
    var continueEditingButton: some View {
        Button("orders.list.label.keepEditing", role: .cancel) {
        }
        .accessibilityIdentifier(BLAccessibilityID.LookupManagement.discardAlertKeepEditingButton)
    }

    /// 未儲存內容將被清除的說明文字
    var discardConfirmationMessage: some View {
        Text("orders.lookup.message.itemHasUnsaved")
    }
}

// MARK: - Preview

#Preview("主檔名稱表單") {
    LookupNameEditorSheet(
        title: "orders.edit.label.addOrderSource",
        message: "orders.edit.message.enterNewOrder",
        namePlaceholder: "orders.edit.label.sourceName",
        submitTitle: "orders.list.button.add"
    ) { _ in
    }
}

#Preview("主檔名稱表單沒有存成功") {
    LookupNameEditorSheet(
        title: "orders.edit.label.addOrderSource",
        message: "orders.edit.message.enterNewOrder",
        namePlaceholder: "orders.edit.label.sourceName",
        submitTitle: "orders.list.button.add",
        draftName: .constant("代購社團"),
        isNameFieldFocused: .constant(false),
        isDiscardConfirmationPresented: .constant(false),
        isDirty: true,
        canSubmit: true,
        closing: .byCaller(isSaving: false),
        problemNotice: nil,
        problem: {
            LookupFormProblemSection(
                problem: .saveFailed,
                saveFailedMessage: "orders.lookup.message.itemAddedTry",
                onLoadLatest: nil
            )
        },
        onSubmit: {}
    )
}
