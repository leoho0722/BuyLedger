//
//  OrderSourceAddFormSheet.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedPresentation
import SwiftUI

/// 新增訂單來源的表單 sheet，輸入、焦點與捨棄確認由共用 Store 的宿主持有
struct OrderSourceAddFormSheet: View {

    // MARK: - Properties

    /// App 語言的 `locale`，用來解析朗讀的文字
    @Environment(\.locale) private var locale

    /// 訂單來源管理共用 Store 的宿主，提供表單的值、焦點與輸入元件的綁定
    let host: OrderSourceManagementStoreFactory.Host

    /// 呈現 sheet 時的表單；Store 清掉表單後，關閉動畫期間仍顯示它
    let presentedForm: LookupAddForm

    /// 把使用者的操作交給訂單來源管理的共用 Store
    let send: @MainActor (
        _ intent: any SharedPresentation.lookups.ordersources.OrderSourceManagementIntent
    ) -> Void

    // MARK: - Body

    /// 名稱欄位與沒有存成功的原因，存檔成功後由 Store 關閉
    var body: some View {
        LookupNameEditorSheet(
            title: LookupCatalogKind.orderSource.addFormTitle,
            message: LookupCatalogKind.orderSource.addFormMessage,
            namePlaceholder: LookupCatalogKind.orderSource.nameFieldPlaceholder,
            submitTitle: "orders.list.button.add",
            draftName: name,
            isNameFieldFocused: isNameFieldFocused,
            isDiscardConfirmationPresented: isDiscardConfirmationPresented,
            isDirty: form.hasUnsavedChanges,
            canSubmit: form.canSubmit,
            closing: .byCaller(isSaving: form.isSaving),
            onCancel: { send(OrderSourceManagementIntent.CancelButtonTapped.shared) },
            onDiscardChanges: { send(OrderSourceManagementIntent.DiscardConfirmed.shared) },
            problemNotice: form.problem?.notice(
                saveFailedMessage: form.saveFailedMessage,
                locale: locale
            ),
            problem: {
                if let problem = form.problem {
                    LookupFormProblemSection(
                        problem: problem,
                        saveFailedMessage: form.saveFailedMessage,
                        onLoadLatest: nil
                    )
                }
            },
            onSubmit: { send(OrderSourceManagementIntent.SaveButtonTapped.shared) }
        )
    }
}

// MARK: - Nested Types

private extension OrderSourceAddFormSheet {

    /// 這個表單送給共用 Store 的意圖
    typealias OrderSourceManagementIntent
        = SharedPresentation.lookups.ordersources.OrderSourceManagementIntent
}

// MARK: - Private Method

private extension OrderSourceAddFormSheet {

    /// 目前的表單；Store 已經清掉時是呈現 sheet 時的內容
    var form: LookupAddForm {
        host.viewState.form?.addition ?? presentedForm
    }

    /// 名稱欄的綁定
    var name: Binding<String> {
        host.binding(
            { ($0.form?.addition ?? presentedForm).name },
            send: { OrderSourceManagementIntent.NameChanged(name: $0) }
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
            host.viewState.form?.addition?.isDiscardConfirmationPresented == true
        } set: { isPresented in
            guard
                !isPresented,
                host.viewState.form?.addition?.isDiscardConfirmationPresented == true
            else {
                return
            }
            send(OrderSourceManagementIntent.DiscardCancelled.shared)
        }
    }
}

// MARK: - Preview

#if DEBUG

/// 組出預覽用的新增訂單來源表單
///
/// - Parameter form: 預覽顯示的固定內容
/// - Returns: 新增訂單來源的表單
@MainActor private func formPreview(_ form: LookupAddForm) -> some View {
    OrderSourceAddFormSheet(
        host: OrderSourceManagementStoreFactory.Handle(
            fixed: .makeSample(form: .addition(form))
        ).host,
        presentedForm: form,
        send: { _ in }
    )
}

#Preview("新增訂單來源") {
    formPreview(.makeSample())
}

#Preview("新增訂單來源沒有存成功") {
    formPreview(
        .makeSample(
            name: "代購社團",
            canSubmit: true,
            hasUnsavedChanges: true,
            problem: .saveFailed
        )
    )
}

#endif
