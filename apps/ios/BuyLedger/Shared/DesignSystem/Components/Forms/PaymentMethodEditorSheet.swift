//
//  PaymentMethodEditorSheet.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/5/23.
//

import LeoKit
import SwiftUI

/// 新增或編輯付款方式時的 sheet 表單，草稿、旗標、焦點與捨棄確認由呼叫端持有
///
/// - Note: 以付款方式分類旗標參數化表單，領域語意由呼叫端決定
struct PaymentMethodEditorSheet<Problem: View>: View {

    // MARK: - Properties

    /// 由 sheet 環境注入的 `dismiss` action
    @Environment(\.dismiss) private var dismiss

    /// 名稱欄位是否持有鍵盤焦點，與 `isNameFieldFocused` 同步
    @FocusState private var isNameFieldKeyboardFocused: Bool

    /// 名稱輸入草稿
    @Binding private var draftName: String

    /// 是否顯示「捨棄變更／繼續編輯」確認彈窗
    @Binding private var isDiscardConfirmationPresented: Bool

    /// 是否標記為銀行匯款類付款方式
    @Binding private var isDraftBankTransfer: Bool

    /// 是否標記為無卡類付款方式
    @Binding private var isDraftCardless: Bool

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

    /// 是否嵌入既有導覽堆疊；預設 `false` 為獨立 sheet
    private let isEmbedded: Bool

    /// 表單上方的說明訊息；`nil` 時不顯示
    private let message: LocalizedStringResource?

    /// 名稱 `TextField` 的 placeholder
    private let namePlaceholder: LocalizedStringResource

    /// 取消鍵的處理
    ///
    /// - Note: 由呼叫端決定；`nil` 時由 `View` 依未儲存變更決定顯示捨棄確認或直接關閉
    private let onCancel: (() -> Void)?

    /// 捨棄確認選擇捨棄後的處理
    ///
    /// - Note: 由呼叫端決定；`nil` 時由 `View` 直接關閉
    private let onDiscardChanges: (() -> Void)?

    /// 提交付款方式時的回呼
    ///
    /// - Note: 名稱與旗標由呼叫端的 `State` 讀取
    private let onSubmit: () -> Void

    /// 名稱欄位下方說明沒有存成功原因的區段
    private let problem: Problem

    /// `problem` 正在說明的原因，出現時捲到那一列並朗讀；沒有時為 `nil`
    private let problemNotice: BLFormProblemNotice?

    /// 提交按鈕的文字
    private let submitTitle: LocalizedStringResource

    /// Sheet 的標題 (顯示在 navigation bar)
    private let title: LocalizedStringResource

    // MARK: - Init

    /// 建立付款方式 sheet，草稿與焦點由呼叫端提供
    ///
    /// - Parameters:
    ///   - title: 導覽標題
    ///   - message: 表單上方說明；`nil` 時不顯示
    ///   - namePlaceholder: 名稱 `TextField` placeholder
    ///   - submitTitle: 提交按鈕文字 (新增用「新增」、編輯用「儲存」)
    ///   - draftName: 名稱輸入草稿
    ///   - isDraftCardless: 是否標記為無卡類付款方式
    ///   - isDraftBankTransfer: 是否標記為銀行匯款類付款方式
    ///   - isNameFieldFocused: 名稱欄位是否持有焦點
    ///   - isDiscardConfirmationPresented: 是否顯示捨棄確認彈窗
    ///   - isDirty: 草稿是否有未儲存的變更
    ///   - canSubmit: 草稿去除空白後是否可以送出
    ///   - closing: 送出之後由誰關閉表單，預設由表單自己關閉
    ///   - onCancel: 取消鍵的處理；`nil` 時由 `View` 依未儲存變更決定顯示捨棄確認或直接關閉
    ///   - onDiscardChanges: 捨棄確認選擇捨棄後的處理；`nil` 時由 `View` 直接關閉
    ///   - isEmbedded: 是否嵌入既有導覽堆疊，預設為 `false` 時以獨立 sheet 呈現
    ///   - problemNotice: `problem` 正在說明的原因，沒有時為 `nil`；沒有預設值，呼叫端才不會漏掉捲動與朗讀
    ///   - problem: 名稱欄位下方說明沒有存成功原因的區段，預設沒有內容
    ///   - onSubmit: 提交付款方式時執行
    init(
        title: LocalizedStringResource,
        message: LocalizedStringResource?,
        namePlaceholder: LocalizedStringResource,
        submitTitle: LocalizedStringResource,
        draftName: Binding<String>,
        isDraftCardless: Binding<Bool>,
        isDraftBankTransfer: Binding<Bool>,
        isNameFieldFocused: Binding<Bool>,
        isDiscardConfirmationPresented: Binding<Bool>,
        isDirty: Bool,
        canSubmit: Bool,
        closing: EditorSheetClosing = .onSubmit,
        onCancel: (() -> Void)? = nil,
        onDiscardChanges: (() -> Void)? = nil,
        isEmbedded: Bool = false,
        problemNotice: BLFormProblemNotice?,
        @ViewBuilder problem: () -> Problem = { EmptyView() },
        onSubmit: @escaping () -> Void
    ) {
        self.title = title
        self.message = message
        self.namePlaceholder = namePlaceholder
        self.submitTitle = submitTitle
        self._draftName = draftName
        self._isDraftCardless = isDraftCardless
        self._isDraftBankTransfer = isDraftBankTransfer
        self._isNameFieldFocused = isNameFieldFocused
        self._isDiscardConfirmationPresented = isDiscardConfirmationPresented
        self.isDirty = isDirty
        self.canSubmit = canSubmit
        self.closing = closing
        self.onCancel = onCancel
        self.onDiscardChanges = onDiscardChanges
        self.isEmbedded = isEmbedded
        self.problemNotice = problemNotice
        self.problem = problem()
        self.onSubmit = onSubmit
    }

    // MARK: - Body

    /// 新增／編輯付款方式的內容
    var body: some View {
        if isEmbedded {
            formContent
        } else {
            NavigationStack {
                formContent
            }
            .presentationDetents([.medium, .large])
            .presentationDragIndicator(.visible)
            // 有未儲存變更時阻擋下滑關閉，避免草稿靜默遺失；取消鍵改以彈窗確認
            .interactiveDismissDisabled(isDirty || closing.isSaving)
            .alert(
                "orders.list.label.discardChanges",
                isPresented: $isDiscardConfirmationPresented
            ) {
                Button("orders.list.label.discardChanges", role: .destructive) {
                    discardChanges()
                }

                Button("orders.list.label.keepEditing", role: .cancel) {
                }
            } message: {
                Text("common.ui.message.paymentMethodHas")
            }
        }
    }
}

// MARK: - Init

extension PaymentMethodEditorSheet where Problem == EmptyView {

    /// 以固定草稿建立付款方式 sheet，供預覽與快照使用；輸入與提交不會保存或送出
    ///
    /// - Parameters:
    ///   - title: 導覽標題
    ///   - message: 表單上方說明；`nil` 時不顯示
    ///   - namePlaceholder: 名稱 `TextField` placeholder
    ///   - submitTitle: 提交按鈕文字
    ///   - initialName: 固定的名稱草稿，空字串時提交按鈕停用
    ///   - isInitialCardless: 固定的無卡旗標
    ///   - isInitialBankTransfer: 固定的銀行匯款旗標
    ///   - isEmbedded: 是否嵌入既有導覽堆疊，預設為 `false`
    ///   - onSubmit: 提交時收到固定草稿與旗標的回呼
    init(
        title: LocalizedStringResource,
        message: LocalizedStringResource?,
        namePlaceholder: LocalizedStringResource,
        submitTitle: LocalizedStringResource,
        initialName: String = "",
        isInitialCardless: Bool = false,
        isInitialBankTransfer: Bool = false,
        isEmbedded: Bool = false,
        onSubmit: @escaping SubmitAction
    ) {
        self.init(
            title: title,
            message: message,
            namePlaceholder: namePlaceholder,
            submitTitle: submitTitle,
            draftName: .constant(initialName),
            isDraftCardless: .constant(isInitialCardless),
            isDraftBankTransfer: .constant(isInitialBankTransfer),
            isNameFieldFocused: .constant(false),
            isDiscardConfirmationPresented: .constant(false),
            isDirty: false,
            canSubmit: !initialName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
            isEmbedded: isEmbedded,
            problemNotice: nil
        ) {
            onSubmit(initialName, isInitialCardless, isInitialBankTransfer)
        }
    }
}

// MARK: - Private Views

private extension PaymentMethodEditorSheet {

    /// 付款方式表單內容，依 `isEmbedded` 決定是否包裝導覽
    @ViewBuilder
    var formContent: some View {
        Form {
            Section {
                BLTextField(namePlaceholder, text: $draftName, focus: $isNameFieldKeyboardFocused)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .accessibilityIdentifier(BLAccessibilityID.LookupManagement.paymentMethodNameField)
            } header: {
                Text("orders.detail.label.paymentMethodName")
            } footer: {
                if let message {
                    Text(message)
                        .font(LKFont.footnote)
                        .foregroundStyle(LKColor.textSecondary)
                }
            }

            // 接在名稱欄位之後，鍵盤開著時仍看得到
            problem

            Section {
                Toggle(isOn: $isDraftCardless) {
                    Text("common.ui.label.markAsCardless")
                }
                .accessibilityIdentifier(
                    BLAccessibilityID.LookupManagement.paymentMethodCardlessToggle
                )
            } footer: {
                Text("common.ui.message.whenEnabledOrders")
                    .font(LKFont.footnote)
                    .foregroundStyle(LKColor.textSecondary)
            }

            Section {
                Toggle(isOn: $isDraftBankTransfer) {
                    Text("common.ui.label.markAsBank")
                }
                .accessibilityIdentifier(
                    BLAccessibilityID.LookupManagement.paymentMethodBankTransferToggle
                )
            } footer: {
                Text("common.ui.message.whenEnabledOrdersUsing")
                    .font(LKFont.footnote)
                    .foregroundStyle(LKColor.textSecondary)
            }
        }
        .blReadableScrollContent(.form)
        .formStyle(.grouped)
        .accessibilityIdentifier(BLAccessibilityID.LookupManagement.paymentMethodEditorRoot)
        .scrollDismissesKeyboard(.interactively)
        .blFocusSync($isNameFieldFocused, with: $isNameFieldKeyboardFocused)
        .blFormProblemFeedback(problemNotice)
        .navigationTitle(Text(title))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if !isEmbedded {
                ToolbarItem(placement: .cancellationAction) {
                    Button(action: cancelEditing) {
                        Image(systemName: "xmark")
                    }
                    .accessibilityLabel(Text("common.action.cancel"))
                    .accessibilityIdentifier(
                        BLAccessibilityID.LookupManagement.paymentMethodCancelButton
                    )
                    .disabled(closing.isSaving)
                }
            }

            ToolbarItem(placement: .confirmationAction) {
                Button(action: submitDraft) {
                    Image(systemName: "checkmark")
                }
                .buttonStyle(.borderedProminent)
                .accessibilityLabel(Text(submitTitle))
                .accessibilityIdentifier(BLAccessibilityID.LookupManagement.paymentMethodSaveButton)
                .keyboardShortcut(.defaultAction)
                .disabled(!canSubmit || closing.isSaving)
            }
        }
    }
}

// MARK: - Nested Types

extension PaymentMethodEditorSheet {

    /// 提交付款方式時使用的 closure，接收名稱與兩個分類旗標
    ///
    /// - Parameters:
    ///   - name: 付款方式名稱
    ///   - isCardless: 是否為無卡付款方式
    ///   - isBankTransfer: 是否為銀行匯款付款方式
    typealias SubmitAction = (_ name: String, _ isCardless: Bool, _ isBankTransfer: Bool) -> Void
}

// MARK: - Private Method

private extension PaymentMethodEditorSheet {

    /// 執行捨棄：有外部處理時交給呼叫端，否則直接關閉表單
    func discardChanges() {
        if let onDiscardChanges {
            onDiscardChanges()
        } else {
            dismiss()
        }
    }

    /// 決定取消鍵的去向：有外部處理時交給呼叫端，否則依未儲存變更決定顯示捨棄確認或直接關閉
    func cancelEditing() {
        if let onCancel {
            onCancel()
        } else if isDirty {
            isDiscardConfirmationPresented = true
        } else {
            dismiss()
        }
    }

    /// 通過可送出檢查後提交付款方式；由呼叫端關閉時表單留在畫面上
    func submitDraft() {
        guard canSubmit, !closing.isSaving else {
            return
        }
        onSubmit()
        if closing == .onSubmit {
            dismiss()
        }
    }
}

// MARK: - Preview

#Preview("orders.edit.label.addPaymentMethod") {
    PaymentMethodEditorSheet(
        title: "orders.edit.label.addPaymentMethod",
        message: "orders.edit.message.enterNewPayment",
        namePlaceholder: "orders.detail.label.paymentMethodName",
        submitTitle: "orders.list.button.add"
    ) { _, _, _ in
    }
}

#Preview("orders.lookup.label.editPaymentMethod") {
    PaymentMethodEditorSheet(
        title: "orders.lookup.label.editPaymentMethod",
        message: "orders.lookup.message.editNameTags",
        namePlaceholder: "orders.detail.label.paymentMethodName",
        submitTitle: "orders.edit.button.save",
        initialName: "銀行匯款",
        isInitialBankTransfer: true
    ) { _, _, _ in
    }
}
