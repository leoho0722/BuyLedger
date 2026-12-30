//
//  OrderEditAddOptionView.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/27.
//

import BuyLedgerSharedPresentation
import LeoKit
import SwiftUI

/// 新增一個訂單主檔選項的頁面，由選擇器推入；沒有新增成功時留在頁內並保留輸入
struct OrderEditAddOptionView: View {

    // MARK: - Properties

    /// App 根層依語言偏好注入的 `locale`
    @Environment(\.locale) private var locale

    /// 名稱頁的鍵盤焦點，實際狀態由宿主的 `focusedField` 持有
    @FocusState private var focusedField: OrderEditViewState.FocusedField?

    /// 要新增的主檔種類
    let kind: OrderEditOptionKind

    /// 新增中的內容；頁面返回的期間是結束之前的內容，還沒開始時為 `nil`
    let addOption: OrderEditAddOption?

    /// 輸入元件的綁定
    let bindings: OrderEditBindings

    /// 把使用者的操作交給訂單表單的共用 Store
    let send: OrderEditStoreFactory.Send

    // MARK: - Body

    /// 付款方式多了分類開關，其他主檔只有名稱欄
    var body: some View {
        switch kind {
        case .paymentMethod:
            paymentMethodEditor

        case .orderSource, .category, .reconciliationStatus:
            nameForm
        }
    }
}

// MARK: - Private Views

private extension OrderEditAddOptionView {

    /// 付款方式的名稱與無卡、銀行匯款分類
    var paymentMethodEditor: some View {
        PaymentMethodEditorSheet(
            title: kind.addFormTitle,
            message: kind.addFormMessage,
            namePlaceholder: kind.namePlaceholder,
            submitTitle: "orders.list.button.add",
            draftName: bindings.addOptionName,
            isDraftCardless: bindings.addOptionIsCardless,
            isDraftBankTransfer: bindings.addOptionIsBankTransfer,
            isNameFieldFocused: bindings.isAddOptionNameFocused,
            // 嵌入時沒有取消鍵，返回鍵直接放棄，不詢問
            isDiscardConfirmationPresented: .constant(false),
            isDirty: false,
            canSubmit: addOption?.canSubmit ?? false,
            isSaving: addOption?.isSaving ?? false,
            isEmbedded: true,
            problemNotice: problemNotice,
            problem: {
                failureSection
            },
            onSubmit: {
                submit()
            }
        )
    }

    /// 只有名稱欄的新增表單
    var nameForm: some View {
        Form {
            Section {
                BLTextField(
                    kind.namePlaceholder,
                    text: bindings.addOptionName,
                    focus: $focusedField,
                    equals: .newOptionName
                )
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .accessibilityIdentifier(BLAccessibilityID.OrderEdit.addOptionNameField)
            } footer: {
                Text(kind.addFormMessage)
                    .font(LKFont.footnote)
                    .foregroundStyle(LKColor.textSecondary)
            }

            // 接在名稱欄位之後，鍵盤開著時仍看得到
            failureSection
        }
        .blReadableScrollContent(.form)
        .formStyle(.grouped)
        .accessibilityIdentifier(BLAccessibilityID.OrderEdit.addOptionRoot)
        .scrollDismissesKeyboard(.interactively)
        .sharedFocus($focusedField, host: bindings.host)
        .blFormProblemFeedback(problemNotice)
        .navigationTitle(Text(kind.addFormTitle))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            confirmToolbarItem
        }
    }

    /// 沒有新增成功的原因
    @ViewBuilder
    var failureSection: some View {
        if let message = addOption?.failureMessage {
            Section {
                Text(message)
                    .foregroundStyle(LKColor.dangerInk)
                    .id(BLFormProblemNotice.Row.problem)
            }
        }
    }

    /// 名稱頁的新增鈕
    var confirmToolbarItem: some ToolbarContent {
        ToolbarItem(placement: .confirmationAction) {
            Button {
                submit()
            } label: {
                Image(systemName: "checkmark")
            }
            .buttonStyle(.borderedProminent)
            .accessibilityLabel(Text("orders.list.button.add"))
            .accessibilityIdentifier(BLAccessibilityID.OrderEdit.addOptionConfirmButton)
            .keyboardShortcut(.defaultAction)
            // 寫入中與名稱空白時共用 Store 都回報不能送出
            .disabled(addOption?.canSubmit != true)
        }
    }
}

// MARK: - Private Method

private extension OrderEditAddOptionView {

    /// 捲動與朗讀用的說明；沒有失敗時為 `nil`
    var problemNotice: BLFormProblemNotice? {
        addOption?.problemNotice(locale: locale)
    }

    /// 送出目前的輸入
    func submit() {
        send(SharedPresentation.orderedit.OrderEditIntent.AddOptionSubmitted.shared)
    }
}

// MARK: - Preview

#if DEBUG

#Preview("新增類別") {
    let viewState = OrderEditViewState.makeSample(
        presentedPicker: .category,
        addOption: OrderEditAddOption(
            kind: .category,
            name: "美妝",
            canSubmit: true,
            hasFailed: false
        )
    )

    NavigationStack {
        OrderEditAddOptionView(
            kind: .category,
            addOption: viewState.addOption,
            bindings: OrderEditBindings(
                host: OrderEditStoreFactory.Handle(fixed: viewState).host,
                editor: .sample
            ),
            send: { _ in }
        )
    }
}

#Preview("付款方式新增失敗") {
    let viewState = OrderEditViewState.makeSample(
        presentedPicker: .paymentMethod,
        addOption: OrderEditAddOption(
            kind: .paymentMethod,
            name: "無卡分期",
            isCardless: true,
            canSubmit: true,
            hasFailed: true
        )
    )

    NavigationStack {
        OrderEditAddOptionView(
            kind: .paymentMethod,
            addOption: viewState.addOption,
            bindings: OrderEditBindings(
                host: OrderEditStoreFactory.Handle(fixed: viewState).host,
                editor: .sample
            ),
            send: { _ in }
        )
    }
}

#endif
