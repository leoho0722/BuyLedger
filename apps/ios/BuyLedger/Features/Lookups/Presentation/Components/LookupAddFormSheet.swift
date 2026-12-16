//
//  LookupAddFormSheet.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/11/17.
//

import ComposableArchitecture
import SwiftUI

/// 新增主檔的表單 sheet，依新增表單是否含付款方式分類呈現付款方式型或名稱型；直接持有子 store 以即時反映草稿與旗標
struct LookupAddFormSheet: View {

    // MARK: - Properties

    /// 新增表單的 scoped store，草稿與旗標由此讀寫
    @Bindable var store: StoreOf<LookupAddFormFeature>

    /// 主檔種類，決定標題、說明與佔位文字
    let kind: LookupCatalogKind

    // MARK: - Body

    /// 依新增表單是否含付款方式分類呈現對應的表單
    var body: some View {
        if store.hasClassification {
            paymentMethodForm
        } else {
            nameForm
        }
    }
}

// MARK: - Private Views

private extension LookupAddFormSheet {

    /// 含付款方式分類旗標的新增表單
    var paymentMethodForm: some View {
        PaymentMethodEditorSheet(
            title: kind.addFormTitle,
            message: kind.addFormMessage,
            namePlaceholder: kind.nameFieldPlaceholder,
            submitTitle: "orders.list.button.add",
            draftName: $store.draftName,
            isDraftCardless: $store.isDraftCardless,
            isDraftBankTransfer: $store.isDraftBankTransfer,
            isDraftCashOnDelivery: $store.isDraftCashOnDelivery,
            isNameFieldFocused: $store.isNameFieldFocused,
            isDiscardConfirmationPresented: $store.isDiscardConfirmationPresented,
            isDirty: store.isDirty,
            canSubmit: store.canSubmit
        ) {
            store.send(.view(.cancelButtonTapped))
        } onDiscardChanges: {
            store.send(.view(.discardChangesButtonTapped))
        } onSubmit: {
            store.send(.view(.saveButtonTapped(name: store.trimmedName, flags: store.draftFlags)))
        }
    }

    /// 只有名稱欄位的新增表單
    var nameForm: some View {
        LookupNameEditorSheet(
            title: kind.addFormTitle,
            message: kind.addFormMessage,
            namePlaceholder: kind.nameFieldPlaceholder,
            submitTitle: "orders.list.button.add",
            draftName: $store.draftName,
            isNameFieldFocused: $store.isNameFieldFocused,
            isDiscardConfirmationPresented: $store.isDiscardConfirmationPresented,
            isDirty: store.isDirty,
            canSubmit: store.canSubmit
        ) {
            store.send(.view(.cancelButtonTapped))
        } onDiscardChanges: {
            store.send(.view(.discardChangesButtonTapped))
        } onSubmit: {
            store.send(.view(.saveButtonTapped(name: store.trimmedName, flags: .none)))
        }
    }
}
