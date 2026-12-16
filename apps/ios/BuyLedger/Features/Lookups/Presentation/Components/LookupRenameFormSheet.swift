//
//  LookupRenameFormSheet.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/11/17.
//

import ComposableArchitecture
import SwiftUI

/// 改名主檔的表單 sheet，草稿與焦點由子 store 持有
struct LookupRenameFormSheet: View {

    // MARK: - Properties

    /// 改名表單的 scoped store，草稿由此讀寫
    @Bindable var store: StoreOf<LookupRenameFormFeature>

    /// 名稱欄位的佔位文字
    let namePlaceholder: LocalizedStringResource

    /// 導覽列標題，依主檔種類決定
    let title: LocalizedStringResource

    // MARK: - Body

    /// 呈現單欄名稱表單，取消、捨棄與送出都交給子 store 的 reducer 處理
    var body: some View {
        LookupNameEditorSheet(
            title: title,
            message: "orders.lookup.message.ordersReferencingName",
            namePlaceholder: namePlaceholder,
            submitTitle: "orders.edit.button.save",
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
            store.send(.view(.saveButtonTapped(name: store.trimmedName)))
        }
    }
}
