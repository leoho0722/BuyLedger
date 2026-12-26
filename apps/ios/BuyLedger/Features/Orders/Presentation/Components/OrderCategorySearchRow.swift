//
//  OrderCategorySearchRow.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/10/19.
//

import LeoKit
import SwiftUI

/// 呈現類別搜尋的普通列，由呼叫端以 binding 與 closure 溝通，固定識別避免結果更新時失焦
struct OrderCategorySearchRow: View {

    // MARK: - Properties

    /// 搜尋文字
    @Binding var searchText: String

    /// 呼叫端的鍵盤焦點
    let focus: FocusState<OrderListViewState.FocusedField?>.Binding

    /// 搜尋欄對應的焦點值
    let field: OrderListViewState.FocusedField

    /// 清除搜尋鈕的 accessibility identifier
    let clearIdentifier: String

    /// 搜尋欄與列的固定 identifier
    let fieldIdentifier: String

    /// 清除搜尋文字的動作
    let onClear: () -> Void

    /// return 送出搜尋的動作
    let onSubmit: () -> Void

    // MARK: - Body

    /// 列設定放在最外層，避免被其他修飾覆寫
    var body: some View {
        HStack(spacing: LKSpacing.spacing8) {
            searchIcon

            searchField

            if !searchText.isEmpty {
                clearButton
            }
        }
        .padding(.horizontal, LKSpacing.spacing8)
        .frame(maxWidth: .infinity, minHeight: LKSize.tapMinIos)
        .font(LKFont.body)
        .foregroundStyle(LKColor.textPrimary)
        .id(fieldIdentifier)
        .listRowInsets(.all, LKSpacing.spacing0)
        .listRowBackground(Capsule().fill(LKColor.bgSubtle))
        .listRowSeparator(.hidden)
    }
}

// MARK: - Private Views

private extension OrderCategorySearchRow {

    /// 搜尋列前方的放大鏡，僅作裝飾
    var searchIcon: some View {
        Image(systemName: "magnifyingglass")
            .foregroundStyle(LKColor.textSecondary)
            .accessibilityHidden(true)
    }

    /// 類別搜尋輸入欄，return 送出搜尋
    var searchField: some View {
        BLTextField(
            "orders.filter.placeholder.searchCategories",
            text: $searchText,
            focus: focus,
            equals: field
        )
        .textFieldStyle(.plain)
        .submitLabel(.search)
        .onSubmit(onSubmit)
        .accessibilityIdentifier(fieldIdentifier)
    }

    /// 搜尋文字清除入口，不改變焦點
    var clearButton: some View {
        Button {
            onClear()
        } label: {
            Image(systemName: "xmark.circle.fill")
                .frame(minWidth: LKSize.tapMinIos, minHeight: LKSize.tapMinIos)
                .foregroundStyle(LKColor.textSecondary)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text("orders.filter.button.clearSearch"))
        .accessibilityIdentifier(clearIdentifier)
    }
}

// MARK: - Preview

#Preview("搜尋列") {
    @Previewable @State var searchText = "保養"
    @Previewable @FocusState var focusedField: OrderListViewState.FocusedField?

    List {
        OrderCategorySearchRow(
            searchText: $searchText,
            focus: $focusedField,
            field: .filterCategorySearch,
            clearIdentifier: "preview.clearSearch",
            fieldIdentifier: "preview.searchField"
        ) {
            searchText = ""
        } onSubmit: {
        }
    }
}
