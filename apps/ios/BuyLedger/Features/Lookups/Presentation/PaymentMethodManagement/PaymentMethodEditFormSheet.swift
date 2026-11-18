//
//  PaymentMethodEditFormSheet.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/11/17.
//

import ComposableArchitecture
import SwiftUI

/// 編輯付款方式的表單 sheet，草稿、旗標與焦點由子 store 持有
struct PaymentMethodEditFormSheet: View {

    // MARK: - Properties

    /// 付款方式編輯表單的 scoped store，草稿與旗標由此讀寫
    @Bindable var store: StoreOf<PaymentMethodEditFormFeature>

    /// 名稱欄位的佔位文字
    let namePlaceholder: LocalizedStringResource

    // MARK: - Body

    /// 呈現付款方式編輯表單，取消、捨棄與送出都交給子 store 的 reducer 處理
    var body: some View {
        PaymentMethodEditorSheet(
            title: "orders.lookup.label.editPaymentMethod",
            message: "orders.lookup.message.editNameTags",
            namePlaceholder: namePlaceholder,
            submitTitle: "orders.edit.button.save",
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
}
