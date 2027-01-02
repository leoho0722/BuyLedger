//
//  OrderFilterCategorySection.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/10/9.
//

import BuyLedgerSharedPresentation
import LeoKit
import SwiftUI

/// 商品類別搜尋、全部列與共用的分組格子
struct OrderFilterCategorySection: View {

    // MARK: - Properties

    /// 搜尋類別的文字
    @Binding var searchText: String

    /// 篩選面板的鍵盤焦點
    let focus: FocusState<OrderListViewState.FocusedField?>.Binding

    /// 篩選面板的暫存內容
    let draft: OrderFilterSheetContent

    /// 把使用者的操作交給訂單清單的共用 Store
    let send: @MainActor (_ intent: any SharedPresentation.orderlist.OrderListIntent) -> Void

    // MARK: - Body

    /// 搜尋採固定識別的普通列，避免 header 隨結果更新重建而使輸入框失焦
    var body: some View {
        Section {
            OrderCategorySearchRow(
                searchText: $searchText,
                focus: focus,
                field: .filterCategorySearch,
                clearIdentifier: BLAccessibilityID.Orders.filterSearchClearButton,
                fieldIdentifier: BLAccessibilityID.Orders.filterSearchField
            ) {
                send(OrderListIntent.SheetSearchChanged(text: ""))
            } onSubmit: {
                focus.wrappedValue = nil
            }
        } header: {
            categoryHeader
        }
        .listSectionMargins(.bottom, LKSpacing.spacing12)
        .textCase(nil)

        Section {
            OrderCategoryAllAndEmptyRows(
                allOptionIdentifier: BLAccessibilityID.Orders.filterCategoryAllOption,
                isAllOptionSelected: draft.selectedCategories.isEmpty,
                isEmpty: draft.categoryGroups.isEmpty
            ) {
                send(OrderListIntent.SheetAllCategoriesTapped.shared)
            }
        }
        .listSectionMargins(.top, LKSpacing.spacing0)

        categoryGrid
    }
}

// MARK: - Private Views

private extension OrderFilterCategorySection {

    /// 商品類別標題沿用系統水平內距，下緣保留搜尋欄間距
    var categoryHeader: some View {
        Text("orders.list.label.itemCategory")
            .frame(maxWidth: .infinity, alignment: .leading)
            .font(LKFont.subhead)
            .foregroundStyle(LKColor.textSecondary)
            .listRowInsets(.bottom, LKSpacing.spacing8)
    }

    /// 依開團活動分組的類別格子
    var categoryGrid: some View {
        OrderCategoryGrid(
            groups: draft.categoryGroups,
            initialColumnCount: 3,
            onCategoryTapped: {
                send(OrderListIntent.SheetCategoryToggled(category: $0))
            },
            onGroupTapped: {
                send(
                    OrderListIntent.SheetCategoryGroupToggled(kind: $0.sharedCategoryGroupKind)
                )
            },
            selected: draft.selectedCategories
        )
        .font(LKFont.subhead)
    }
}

// MARK: - Nested Types

private extension OrderFilterCategorySection {

    /// 這個區段送給共用 Store 的意圖
    typealias OrderListIntent = SharedPresentation.orderlist.OrderListIntent
}

// MARK: - Preview

#if DEBUG

#Preview("商品類別分組與搜尋") {
    @Previewable @FocusState var focusedField: OrderListViewState.FocusedField?

    List {
        OrderFilterCategorySection(
            searchText: .constant(""),
            focus: $focusedField,
            draft: OrderFilterPreviewFixtures().makeSheet(),
            send: { _ in }
        )
    }
    .environment(\.defaultMinListRowHeight, LKSize.tapMinIos)
}

#endif
