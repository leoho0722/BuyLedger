//
//  OrderCategorySearchRow.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/10/19.
//

import ComposableArchitecture
import SwiftUI

/// 呈現類別搜尋的普通列，不綁 store，由宿主以 binding 與 closure 溝通，固定識別並同步宿主的搜尋焦點
struct OrderCategorySearchRow: View {

    // MARK: - Properties

    /// 元件內的搜尋欄焦點，與宿主的焦點狀態雙向同步
    @FocusState private var isFieldFocused: Bool

    /// 宿主的搜尋欄焦點狀態
    @Binding var isSearchFieldFocused: Bool

    /// 搜尋文字
    @Binding var searchText: String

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
        HStack(spacing: BLSpacing.small) {
            searchIcon

            searchField

            if !searchText.isEmpty {
                clearButton
            }
        }
        .padding(.horizontal, BLSpacing.small)
        .frame(maxWidth: .infinity, minHeight: BLHitTarget.minimum)
        .blTextStyle(.body)
        .foregroundStyle(.blLabel)
        .bind($isSearchFieldFocused, to: $isFieldFocused)
        .id(fieldIdentifier)
        .listRowInsets(.all, 0)
        .listRowBackground(Capsule().fill(.blFillTertiary))
        .listRowSeparator(.hidden)
    }
}

// MARK: - Private Views

private extension OrderCategorySearchRow {

    /// 搜尋列前方的放大鏡，僅作裝飾
    var searchIcon: some View {
        Image(systemName: "magnifyingglass")
            .foregroundStyle(.blSecondaryLabel)
            .accessibilityHidden(true)
    }

    /// 類別搜尋輸入欄，return 送出搜尋
    var searchField: some View {
        BLTextField(
            "orders.filter.placeholder.searchCategories",
            text: $searchText,
            focus: $isFieldFocused
        )
        .textFieldStyle(.plain)
        .submitLabel(.search)
        .onSubmit(onSubmit)
        .accessibilityIdentifier(fieldIdentifier)
    }

    /// 搜尋文字清除入口，焦點與宿主的選取值保持原值
    var clearButton: some View {
        Button {
            onClear()
        } label: {
            Image(systemName: "xmark.circle.fill")
                .frame(minWidth: BLHitTarget.minimum, minHeight: BLHitTarget.minimum)
                .foregroundStyle(.blSecondaryLabel)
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
    @Previewable @State var isSearchFieldFocused = false

    List {
        OrderCategorySearchRow(
            isSearchFieldFocused: $isSearchFieldFocused,
            searchText: $searchText,
            clearIdentifier: "preview.clearSearch",
            fieldIdentifier: "preview.searchField"
        ) {
            searchText = ""
        } onSubmit: {
        }
    }
}
