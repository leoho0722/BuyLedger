//
//  LookupManagementFormSheet.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedPresentation
import SwiftUI

/// 商品類別與對帳狀態的新增與改名表單 sheet，輸入、焦點與捨棄確認由共用 Store 的宿主持有
struct LookupManagementFormSheet: View {

    // MARK: - Properties

    /// App 語言的 `locale`，用來解析朗讀的文字
    @Environment(\.locale) private var locale

    /// 主檔種類，決定標題、說明與佔位文字
    let kind: LookupManagedKind

    /// 主檔管理共用 Store 的宿主，提供表單的值、焦點與輸入元件的綁定
    let host: LookupManagementStoreFactory.Host

    /// 呈現 sheet 時的表單；Store 清掉表單後，關閉動畫期間仍顯示它
    let presentedForm: LookupManagementViewState.Form

    /// 使用者對表單的操作
    let onAction: @MainActor (_ action: LookupManagementAction) -> Void

    // MARK: - Body

    /// 依開啟的表單顯示新增或改名，存檔成功後由 Store 關閉
    var body: some View {
        switch host.viewState.form ?? presentedForm {
        case .addition(let form):
            additionSheet(form)

        case .renaming(let form):
            renamingSheet(form)
        }
    }
}

// MARK: - Private Views

private extension LookupManagementFormSheet {

    /// 新增項目的表單
    ///
    /// - Parameter form: 新增表單的值
    /// - Returns: 單欄名稱表單
    func additionSheet(_ form: LookupAddForm) -> some View {
        LookupNameEditorSheet(
            title: kind.catalogKind.addFormTitle,
            message: kind.catalogKind.addFormMessage,
            namePlaceholder: kind.catalogKind.nameFieldPlaceholder,
            submitTitle: "orders.list.button.add",
            draftName: name,
            isNameFieldFocused: isNameFieldFocused,
            isDiscardConfirmationPresented: isDiscardConfirmationPresented,
            isDirty: form.hasUnsavedChanges,
            canSubmit: form.canSubmit,
            closing: .byCaller(isSaving: form.isSaving),
            onCancel: { onAction(.formCancelTapped) },
            onDiscardChanges: { onAction(.discardConfirmed) },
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
            onSubmit: { onAction(.formSaveTapped) }
        )
    }

    /// 重新命名項目的表單
    ///
    /// - Parameter form: 改名表單的值
    /// - Returns: 單欄名稱表單
    func renamingSheet(_ form: LookupRenameForm) -> some View {
        LookupNameEditorSheet(
            title: renamingTitle,
            message: "orders.lookup.message.ordersReferencingName",
            namePlaceholder: kind.catalogKind.nameFieldPlaceholder,
            submitTitle: "orders.edit.button.save",
            draftName: name,
            isNameFieldFocused: isNameFieldFocused,
            isDiscardConfirmationPresented: isDiscardConfirmationPresented,
            isDirty: form.hasUnsavedChanges,
            canSubmit: form.canSubmit,
            closing: .byCaller(isSaving: form.isSaving),
            onCancel: { onAction(.formCancelTapped) },
            onDiscardChanges: { onAction(.discardConfirmed) },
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
            onSubmit: { onAction(.formSaveTapped) }
        )
    }

    /// 沒有存成功的原因；沒有原因時不顯示
    ///
    /// - Parameters:
    ///   - problem: 沒有存成功的原因
    ///   - saveFailedMessage: 寫入失敗時顯示的文字
    /// - Returns: 說明原因的區段
    @ViewBuilder
    func problemSection(
        _ problem: LookupFormProblem?,
        saveFailedMessage: LocalizedStringResource
    ) -> some View {
        if let problem {
            LookupFormProblemSection(
                problem: problem,
                saveFailedMessage: saveFailedMessage,
                onLoadLatest: nil
            )
        }
    }
}

// MARK: - Nested Types

private extension LookupManagementFormSheet {

    /// 這個表單送給共用 Store 的意圖
    typealias LookupManagementIntent
        = SharedPresentation.lookups.management.LookupManagementIntent
}

// MARK: - Private Method

private extension LookupManagementFormSheet {

    /// 改名表單的標題，依主檔種類決定
    var renamingTitle: LocalizedStringResource {
        switch kind {
        case .category:
            "orders.lookup.label.renameProductCategory"

        case .reconciliationStatus:
            "orders.lookup.label.renameStatus"
        }
    }

    /// 名稱欄的綁定
    var name: Binding<String> {
        host.binding(
            { ($0.form ?? presentedForm).name },
            send: { LookupManagementIntent.NameChanged(name: $0) }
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
            onAction(.discardCancelled)
        }
    }
}

// MARK: - Preview

#if DEBUG

/// 組出預覽用的商品類別表單
///
/// - Parameter form: 預覽顯示的固定內容
/// - Returns: 商品類別的表單
@MainActor private func formPreview(_ form: LookupManagementViewState.Form) -> some View {
    LookupManagementFormSheet(
        kind: .category,
        host: LookupManagementStoreFactory.Handle(fixed: .makeSample(form: form)).host,
        presentedForm: form,
        onAction: { _ in }
    )
}

#Preview("新增商品類別") {
    formPreview(.addition(.makeSample()))
}

#Preview("商品類別改名沒有存成功") {
    formPreview(
        .renaming(
            .makeSample(
                originalName: "服飾",
                name: "衣服",
                canSubmit: true,
                hasUnsavedChanges: true,
                problem: .saveFailed
            )
        )
    )
}

#endif
