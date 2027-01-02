//
//  OrderCategoryPickerSheet.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/10/18.
//

import BuyLedgerSharedPresentation
import LeoKit
import SwiftUI

/// 寬版訂單頁的類別暫存多選、搜尋與完成表單，暫存內容與捨棄確認由訂單清單的共用 Store 持有
struct OrderCategoryPickerSheet: View {

    // MARK: - Properties

    /// 搜尋欄的鍵盤焦點
    ///
    /// - Note: 實際狀態由宿主的 `focusedField` 持有
    @FocusState private var focusedField: OrderListViewState.FocusedField?

    /// 訂單清單共用 Store 的宿主，提供暫存內容、焦點與輸入元件的綁定
    let host: OrderListStoreFactory.Host

    /// 呈現 sheet 時的暫存內容；Store 清掉選擇器後，關閉動畫期間仍顯示它
    let presentedPicker: OrderCategoryPickerContent

    /// 把使用者的操作交給訂單清單的共用 Store
    let send: @MainActor (_ intent: any SharedPresentation.orderlist.OrderListIntent) -> Void

    // MARK: - Body

    /// 搜尋採固定識別的普通列，避免 header 隨結果更新重建而使輸入框失焦
    var body: some View {
        NavigationStack {
            categoryList
                .navigationTitle(Text("orders.list.label.category1"))
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    pickerToolbar
                }
        }
        .interactiveDismissDisabled(draft.hasUnappliedChanges)
        .presentationSizing(.form)
        .presentationDragIndicator(.visible)
        .alert(
            "orders.list.label.discardChanges",
            isPresented: isDiscardConfirmationPresented
        ) {
            discardButtons
        } message: {
            Text("orders.list.message.filtersNotApplied")
        }
    }
}

// MARK: - Private Views

private extension OrderCategoryPickerSheet {

    /// 類別選擇清單與搜尋列
    var categoryList: some View {
        List {
            Section {
                OrderCategorySearchRow(
                    searchText: searchText,
                    focus: $focusedField,
                    field: .categoryPickerSearch,
                    clearIdentifier: BLAccessibilityID.Orders.categoryPickerSearchClearButton,
                    fieldIdentifier: BLAccessibilityID.Orders.categoryPickerSearchField
                ) {
                    send(OrderListIntent.PickerSearchChanged(text: ""))
                } onSubmit: {
                    focusedField = nil
                }
            }
            .listSectionMargins(.bottom, LKSpacing.spacing12)

            Section {
                OrderCategoryAllAndEmptyRows(
                    allOptionIdentifier: BLAccessibilityID.Orders.categoryPickerAllOption,
                    isAllOptionSelected: draft.selectedCategories.isEmpty,
                    isEmpty: draft.categoryGroups.isEmpty
                ) {
                    send(OrderListIntent.PickerAllCategoriesTapped.shared)
                }
            }
            .listSectionMargins(.top, LKSpacing.spacing0)

            OrderCategoryGrid(
                groups: draft.categoryGroups,
                initialColumnCount: 4,
                onCategoryTapped: {
                    send(OrderListIntent.PickerCategoryToggled(category: $0))
                },
                onGroupTapped: {
                    send(
                        OrderListIntent.PickerCategoryGroupToggled(kind: $0.sharedCategoryGroupKind)
                    )
                },
                selected: draft.selectedCategories
            )
            .font(LKFont.subhead)
        }
        .listStyle(.insetGrouped)
        .environment(\.defaultMinListRowHeight, LKSize.tapMinIos)
        .accessibilityIdentifier(BLAccessibilityID.Orders.categoryPickerSheet)
        .scrollDismissesKeyboard(.interactively)
        .sharedFocus($focusedField, host: host)
    }

    /// 選擇器頂部的取消與完成入口
    @ToolbarContentBuilder
    var pickerToolbar: some ToolbarContent {
        ToolbarItem(placement: .cancellationAction) {
            cancelButton
        }

        ToolbarItem(placement: .confirmationAction) {
            doneButton
        }
    }

    /// 取消，有未套用變更時由共用 Store 顯示確認
    var cancelButton: some View {
        Button {
            send(OrderListIntent.PickerCancelTapped.shared)
        } label: {
            Image(systemName: "xmark")
                .frame(minWidth: LKSize.tapMinIos, minHeight: LKSize.tapMinIos)
                .contentShape(Rectangle())
        }
        .accessibilityLabel(Text("common.action.cancel"))
        .accessibilityIdentifier(BLAccessibilityID.Orders.categoryPickerCancelButton)
    }

    /// 將完整暫存集合交給清單提交
    var doneButton: some View {
        Button {
            send(OrderListIntent.PickerDoneTapped.shared)
        } label: {
            Text("common.action.button.done")
                .frame(minHeight: LKSize.tapMinIos)
                .font(LKFont.body)
                .contentShape(Rectangle())
        }
        .buttonStyle(.borderedProminent)
        .accessibilityIdentifier(BLAccessibilityID.Orders.categoryPickerDoneButton)
    }

    /// 捨棄確認的捨棄與繼續編輯按鈕
    @ViewBuilder
    var discardButtons: some View {
        Button("orders.list.label.discardChanges", role: .destructive) {
            send(OrderListIntent.PickerDiscardConfirmed.shared)
        }

        Button("orders.list.label.keepEditing", role: .cancel) {}
    }
}

// MARK: - Nested Types

private extension OrderCategoryPickerSheet {

    /// 這個表單送給共用 Store 的意圖
    typealias OrderListIntent = SharedPresentation.orderlist.OrderListIntent
}

// MARK: - Private Method

private extension OrderCategoryPickerSheet {

    /// 目前的暫存內容；Store 已經清掉時是呈現 sheet 時的內容
    var draft: OrderCategoryPickerContent {
        host.viewState.categoryPicker ?? presentedPicker
    }

    /// 搜尋文字的綁定
    var searchText: Binding<String> {
        host.binding(
            { ($0.categoryPicker ?? presentedPicker).searchText },
            send: { OrderListIntent.PickerSearchChanged(text: $0) }
        )
    }

    /// 捨棄確認的呈現綁定；選擇捨棄時 Store 已經清掉選擇器，只在繼續編輯時通知
    var isDiscardConfirmationPresented: Binding<Bool> {
        Binding {
            // 只看 Store 目前的選擇器；關閉動畫期間的 `presentedPicker` 可能還留著確認中的狀態
            host.viewState.categoryPicker?.isDiscardConfirmationPresented == true
        } set: { isPresented in
            guard !isPresented,
                  host.viewState.categoryPicker?.isDiscardConfirmationPresented == true else {
                return
            }
            send(OrderListIntent.PickerDiscardCancelled.shared)
        }
    }
}

// MARK: - Preview

#if DEBUG

#Preview("類別選擇器 (兩組展開與長名稱)") {
    let picker = OrderFilterPreviewFixtures().makePicker(categories: ["美妝", "書籍"])
    OrderCategoryPickerSheet(
        host: OrderListStoreFactory.Handle(fixed: .makeSample(categoryPicker: picker)).host,
        presentedPicker: picker,
        send: { _ in }
    )
}

#endif
