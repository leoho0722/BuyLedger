//
//  PaymentMethodManagementFormSheet.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedPresentation
import SwiftUI

/// 付款方式的新增與編輯表單 sheet，輸入、焦點與確認框由共用 Store 的宿主持有
struct PaymentMethodManagementFormSheet: View {

    // MARK: - Properties

    /// App 語言的 `locale`，用來解析朗讀的文字
    @Environment(\.locale) private var locale

    /// 付款方式管理共用 Store 的宿主，提供表單的值、焦點與輸入元件的綁定
    let host: PaymentMethodManagementStoreFactory.Host

    /// 呈現 sheet 時的表單；Store 清掉表單後，關閉動畫期間仍顯示它
    let presentedForm: PaymentMethodManagementViewState.Form

    /// 把使用者的操作交給付款方式管理的共用 Store
    let send: @MainActor (
        _ intent: any SharedPresentation.lookups.paymentmethods.PaymentMethodManagementIntent
    ) -> Void

    // MARK: - Body

    /// 依開啟的表單顯示新增或編輯，存檔成功後由 Store 關閉
    var body: some View {
        switch host.viewState.form ?? presentedForm {
        case .addition(let form):
            additionSheet(form)

        case .editing(let form):
            editingSheet(form)
                .alert(
                    "orders.lookup.label.correctPaymentMethod",
                    isPresented: isCorrectionConfirmationPresented,
                    presenting: host.viewState.correctionOrderCount
                ) { _ in
                    correctionButtons
                } message: {
                    correctionMessage(affectedOrderCount: $0)
                }
        }
    }
}

// MARK: - Private Views

private extension PaymentMethodManagementFormSheet {

    /// 新增付款方式的表單
    ///
    /// - Parameter form: 新增表單的值
    /// - Returns: 名稱與兩個分類開關的表單
    func additionSheet(_ form: LookupAddForm) -> some View {
        PaymentMethodEditorSheet(
            title: LookupCatalogKind.paymentMethod.addFormTitle,
            message: LookupCatalogKind.paymentMethod.addFormMessage,
            namePlaceholder: LookupCatalogKind.paymentMethod.nameFieldPlaceholder,
            submitTitle: "orders.list.button.add",
            draftName: name,
            isDraftCardless: isCardless,
            isDraftBankTransfer: isBankTransfer,
            isNameFieldFocused: isNameFieldFocused,
            isDiscardConfirmationPresented: isDiscardConfirmationPresented,
            isDirty: form.hasUnsavedChanges,
            canSubmit: form.canSubmit,
            closing: .byCaller(isSaving: form.isSaving),
            onCancel: { send(PaymentMethodManagementIntent.CancelTapped.shared) },
            onDiscardChanges: { send(PaymentMethodManagementIntent.DiscardConfirmed.shared) },
            problemNotice: form.problem?.notice(
                saveFailedMessage: form.saveFailedMessage,
                locale: locale
            ),
            problem: {
                problemSection(
                    form.problem,
                    saveFailedMessage: form.saveFailedMessage
                )
            },
            onSubmit: { send(PaymentMethodManagementIntent.SaveTapped.shared) }
        )
    }

    /// 編輯付款方式的表單
    ///
    /// - Parameter form: 編輯表單的值
    /// - Returns: 名稱與兩個分類開關的表單
    func editingSheet(_ form: PaymentMethodEditForm) -> some View {
        PaymentMethodEditorSheet(
            title: "orders.lookup.label.editPaymentMethod",
            message: "orders.lookup.message.editNameTags",
            namePlaceholder: LookupCatalogKind.paymentMethod.nameFieldPlaceholder,
            submitTitle: "orders.edit.button.save",
            draftName: name,
            isDraftCardless: isCardless,
            isDraftBankTransfer: isBankTransfer,
            isNameFieldFocused: isNameFieldFocused,
            isDiscardConfirmationPresented: isDiscardConfirmationPresented,
            isDirty: form.hasUnsavedChanges,
            canSubmit: form.canSubmit,
            closing: .byCaller(isSaving: form.isSaving),
            onCancel: { send(PaymentMethodManagementIntent.CancelTapped.shared) },
            onDiscardChanges: { send(PaymentMethodManagementIntent.DiscardConfirmed.shared) },
            problemNotice: form.problem?.notice(
                saveFailedMessage: form.saveFailedMessage,
                locale: locale
            ),
            problem: {
                problemSection(
                    form.problem,
                    saveFailedMessage: form.saveFailedMessage,
                    onLoadLatest: { send(PaymentMethodManagementIntent.LoadLatestTapped.shared) }
                )
            },
            onSubmit: { send(PaymentMethodManagementIntent.SaveTapped.shared) }
        )
    }

    /// 沒有存成功的原因；沒有原因時不顯示
    ///
    /// - Parameters:
    ///   - problem: 沒有存成功的原因
    ///   - saveFailedMessage: 寫入失敗時顯示的文字
    ///   - onLoadLatest: 載入最新內容的處理；不能載入最新內容的表單為 `nil`
    /// - Returns: 說明原因的區段
    @ViewBuilder
    func problemSection(
        _ problem: LookupFormProblem?,
        saveFailedMessage: LocalizedStringResource,
        onLoadLatest: (() -> Void)? = nil
    ) -> some View {
        if let problem {
            LookupFormProblemSection(
                problem: problem,
                saveFailedMessage: saveFailedMessage,
                onLoadLatest: onLoadLatest
            )
        }
    }

    /// 確認更正與取消的按鈕；取消後表單保留輸入
    @ViewBuilder
    var correctionButtons: some View {
        Button("orders.detail.label.confirmCorrection", role: .destructive) {
            send(PaymentMethodManagementIntent.CorrectionConfirmed.shared)
        }

        Button("common.action.cancel", role: .cancel) {
            send(PaymentMethodManagementIntent.CorrectionCancelled.shared)
        }
    }

    /// 說明要重新計算幾筆訂單的文字
    ///
    /// - Parameter affectedOrderCount: 要重新計算的訂單筆數
    /// - Returns: 更正確認的內文
    func correctionMessage(affectedOrderCount: Int) -> some View {
        Text(
            LocalizedStringResource(
                "orders.lookup.message.confirmRecalculateNotice",
                defaultValue: "\(affectedOrderCount)"
            )
        )
    }
}

// MARK: - Nested Types

private extension PaymentMethodManagementFormSheet {

    /// 這個表單送給共用 Store 的意圖
    typealias PaymentMethodManagementIntent
        = SharedPresentation.lookups.paymentmethods.PaymentMethodManagementIntent
}

// MARK: - Private Method

private extension PaymentMethodManagementFormSheet {

    /// 名稱欄的綁定
    var name: Binding<String> {
        host.binding(
            { ($0.form ?? presentedForm).name },
            send: { PaymentMethodManagementIntent.NameChanged(name: $0) }
        )
    }

    /// 無卡開關的綁定
    var isCardless: Binding<Bool> {
        host.binding(
            { ($0.form ?? presentedForm).isCardless },
            send: { PaymentMethodManagementIntent.CardlessChanged(isOn: $0) }
        )
    }

    /// 銀行匯款開關的綁定
    var isBankTransfer: Binding<Bool> {
        host.binding(
            { ($0.form ?? presentedForm).isBankTransfer },
            send: { PaymentMethodManagementIntent.BankTransferChanged(isOn: $0) }
        )
    }

    /// 名稱欄焦點的綁定，焦點由宿主保存
    var isNameFieldFocused: Binding<Bool> {
        Binding {
            host.focusedField == .name
        } set: {
            host.focusedField = $0 ? .name : nil
        }
    }

    /// 捨棄確認的呈現綁定；選擇捨棄時 Store 已經清掉表單，只在繼續編輯時通知
    var isDiscardConfirmationPresented: Binding<Bool> {
        Binding {
            // 只看 Store 目前的表單：清掉後不能沿用 `presentedForm`，否則確認框不會關閉
            host.viewState.form?.isDiscardConfirmationPresented == true
        } set: { isPresented in
            guard !isPresented, host.viewState.form?.isDiscardConfirmationPresented == true else {
                return
            }
            send(PaymentMethodManagementIntent.DiscardCancelled.shared)
        }
    }

    /// 更正確認的呈現綁定；alert 只能以按鈕關閉，結果由按鈕送出
    var isCorrectionConfirmationPresented: Binding<Bool> {
        Binding {
            host.viewState.correctionOrderCount != nil
        } set: { _ in
        }
    }
}

// MARK: - Preview

#if DEBUG

/// 組出預覽用的付款方式表單
///
/// - Parameters:
///   - form: 預覽顯示的固定內容
///   - correctionOrderCount: 等待確認的更正要重新計算的訂單筆數
/// - Returns: 付款方式的表單
@MainActor private func formPreview(
    _ form: PaymentMethodManagementViewState.Form,
    correctionOrderCount: Int? = nil
) -> some View {
    PaymentMethodManagementFormSheet(
        host: PaymentMethodManagementStoreFactory.Handle(
            fixed: .makeSample(form: form, correctionOrderCount: correctionOrderCount)
        ).host,
        presentedForm: form,
        send: { _ in }
    )
}

#Preview("新增付款方式") {
    formPreview(.addition(.makeSample()))
}

#Preview("編輯付款方式時內容已在別處修改") {
    formPreview(
        .editing(
            .makeSample(
                name: "銀行匯款",
                isBankTransfer: true,
                canSubmit: false,
                hasUnsavedChanges: true,
                problem: .changedElsewhere
            )
        )
    )
}

#Preview("付款方式的更正確認") {
    formPreview(
        .editing(.makeSample(name: "銀行匯款", isBankTransfer: true, hasUnsavedChanges: true)),
        correctionOrderCount: 3
    )
}

#endif
