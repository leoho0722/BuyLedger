//
//  OrderFilterSheet.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/5/29.
//

import BuyLedgerSharedPresentation
import LeoKit
import SwiftUI

/// 窄版訂單頁的日期、付款方式與類別篩選表單，暫存內容與捨棄確認由訂單清單的共用 Store 持有
struct OrderFilterSheet: View {

    // MARK: - Properties

    /// 目前的動態字級，無障礙字級時條件標題與清除鈕上下排列
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// 類別搜尋欄的鍵盤焦點
    ///
    /// - Note: 實際狀態由宿主的 `focusedField` 持有
    @FocusState private var focusedField: OrderListViewState.FocusedField?

    /// 訂單清單共用 Store 的宿主，提供暫存內容、焦點與輸入元件的綁定
    let host: OrderListStoreFactory.Host

    /// 呈現 sheet 時的暫存內容；Store 清掉面板後，關閉動畫期間仍顯示它
    let presentedSheet: OrderFilterSheetContent

    /// 把使用者的操作交給訂單清單的共用 Store
    let send: @MainActor (_ intent: any SharedPresentation.orderlist.OrderListIntent) -> Void

    // MARK: - Body

    /// 依序呈現篩選條件、兩列選單與類別區段
    var body: some View {
        NavigationStack {
            List {
                Section {
                    OrderFilterDateRow(datePeriod: datePeriod)

                    OrderFilterPaymentMethodRow(
                        paymentMethod: paymentMethod,
                        availablePaymentMethods: host.viewState.availablePaymentMethods
                    )
                } header: {
                    conditionsHeader
                }
                .textCase(nil)

                OrderFilterCategorySection(
                    searchText: searchText,
                    focus: $focusedField,
                    draft: draft,
                    send: send
                )
            }
            .listStyle(.insetGrouped)
            .environment(\.defaultMinListRowHeight, LKSize.tapMinIos)
            .accessibilityIdentifier(BLAccessibilityID.Orders.filterSheet)
            .scrollDismissesKeyboard(.interactively)
            .sharedFocus($focusedField, host: host)
            .navigationTitle(Text("orders.list.label.filter"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                filterToolbar
            }
        }
        // 有未套用變更時先確認捨棄
        .interactiveDismissDisabled(draft.hasUnappliedChanges)
        .presentationDetents([.medium, .large])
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

private extension OrderFilterSheet {

    /// 篩選條件標題與清除暫存入口，預設值時由系統停用
    var conditionsHeader: some View {
        conditionsLayout {
            Text("orders.filter.label.conditions")
                .fixedSize(horizontal: false, vertical: true)
                .font(LKFont.subhead)
                .foregroundStyle(LKColor.textSecondary)

            if !dynamicTypeSize.isAccessibilitySize {
                Spacer(minLength: LKSpacing.spacing8)
            }

            clearFiltersButton
        }
    }

    /// 重設暫存日期、付款方式與類別，套用前不提交
    var clearFiltersButton: some View {
        Button {
            send(OrderListIntent.SheetClearTapped.shared)
        } label: {
            Label("orders.filter.button.clearFilters", systemImage: "arrow.counterclockwise")
                .fixedSize(horizontal: false, vertical: true)
                .frame(minHeight: LKSize.tapMinIos)
                .labelStyle(.titleAndIcon)
                .font(LKFont.subhead)
                .contentShape(Rectangle())
        }
        .disabled(!draft.hasActiveFilters)
        .accessibilityIdentifier(BLAccessibilityID.Orders.filterClearButton)
    }

    /// 篩選表單頂部的取消與套用入口
    @ToolbarContentBuilder
    var filterToolbar: some ToolbarContent {
        ToolbarItem(placement: .cancellationAction) {
            cancelButton
        }

        ToolbarItem(placement: .confirmationAction) {
            applyButton
        }
    }

    /// 取消並在必要時確認捨棄尚未套用的篩選
    var cancelButton: some View {
        Button {
            send(OrderListIntent.SheetCancelTapped.shared)
        } label: {
            Image(systemName: "xmark")
        }
        .accessibilityLabel(Text("common.action.cancel"))
        .accessibilityIdentifier(BLAccessibilityID.Orders.filterCancelButton)
    }

    /// 套用目前選取的日期、付款方式與類別
    var applyButton: some View {
        Button("orders.list.button.apply") {
            send(OrderListIntent.SheetApplyTapped.shared)
        }
        .buttonStyle(.borderedProminent)
        .accessibilityIdentifier(BLAccessibilityID.Orders.filterApplyButton)
    }

    /// 捨棄確認的捨棄與繼續編輯按鈕
    @ViewBuilder
    var discardButtons: some View {
        Button("orders.list.label.discardChanges", role: .destructive) {
            send(OrderListIntent.SheetDiscardConfirmed.shared)
        }

        Button("orders.list.label.keepEditing", role: .cancel) {}
    }
}

// MARK: - Nested Types

private extension OrderFilterSheet {

    /// 這個表單送給共用 Store 的意圖
    typealias OrderListIntent = SharedPresentation.orderlist.OrderListIntent
}

// MARK: - Private Method

private extension OrderFilterSheet {

    /// 條件標題與清除鈕的排列：一般字級左右並排，輔助使用的字級上下排列
    var conditionsLayout: AnyLayout {
        dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: LKSpacing.spacing4))
            : AnyLayout(
                HStackLayout(alignment: .firstTextBaseline, spacing: LKSpacing.spacing8)
            )
    }

    /// 目前的暫存內容；Store 已經清掉時是呈現 sheet 時的內容
    var draft: OrderFilterSheetContent {
        host.viewState.filterSheet ?? presentedSheet
    }

    /// 暫存日期區間的綁定
    var datePeriod: Binding<OrderDatePeriod> {
        binding(
            { $0.datePeriod },
            send: { OrderListIntent.SheetDatePeriodSelected(period: $0.sharedDatePeriod) }
        )
    }

    /// 暫存付款方式的綁定
    var paymentMethod: Binding<String?> {
        binding(
            { $0.selectedPaymentMethod },
            send: { OrderListIntent.SheetPaymentMethodSelected(paymentMethod: $0) }
        )
    }

    /// 類別搜尋文字的綁定
    var searchText: Binding<String> {
        binding({ $0.searchText }, send: { OrderListIntent.SheetSearchChanged(text: $0) })
    }

    /// 捨棄確認的呈現綁定；選擇捨棄時 Store 已經清掉面板，只在繼續編輯時通知
    var isDiscardConfirmationPresented: Binding<Bool> {
        Binding {
            // 只看 Store 目前的面板；關閉動畫期間的 `presentedSheet` 可能還留著確認中的狀態
            host.viewState.filterSheet?.isDiscardConfirmationPresented == true
        } set: { isPresented in
            guard !isPresented,
                  host.viewState.filterSheet?.isDiscardConfirmationPresented == true else {
                return
            }
            send(OrderListIntent.SheetDiscardCancelled.shared)
        }
    }

    /// 建立暫存內容的綁定，讀的是宿主目前的面板，寫入時送出意圖
    ///
    /// - Parameters:
    ///   - read: 從暫存內容取出欄位
    ///   - makeIntent: 把寫入的值包成意圖
    /// - Returns: 寫入後立即讀回新值的綁定
    func binding<Value: Sendable>(
        _ read: @escaping @MainActor (_ draft: OrderFilterSheetContent) -> Value,
        send makeIntent: @escaping @MainActor (_ value: Value) -> any OrderListIntent
    ) -> Binding<Value> {
        host.binding({ read($0.filterSheet ?? presentedSheet) }, send: makeIntent)
    }
}

// MARK: - Preview

#if DEBUG

/// 組出預覽用的篩選面板
///
/// - Parameter sheet: 預覽顯示的暫存內容
/// - Returns: 篩選面板
@MainActor
private func filterSheetPreview(_ sheet: OrderFilterSheetContent) -> some View {
    OrderFilterSheet(
        host: OrderListStoreFactory.Handle(
            fixed: OrderFilterPreviewFixtures().makeViewState(filterSheet: sheet)
        ).host,
        presentedSheet: sheet,
        send: { _ in }
    )
}

#Preview("整合篩選 sheet (.all + nil)") {
    filterSheetPreview(OrderFilterPreviewFixtures().makeSheet())
}

#Preview("整合篩選 sheet (.thisMonth + 美妝)") {
    filterSheetPreview(
        OrderFilterPreviewFixtures().makeSheet(datePeriod: .thisMonth, categories: ["美妝"])
    )
}

#Preview("整合篩選 sheet (兩組展開含長名稱)") {
    filterSheetPreview(
        OrderFilterPreviewFixtures().makeSheet(
            datePeriod: .thisMonth,
            categories: ["美妝", "書籍"],
            paymentMethod: "信用卡"
        )
    )
}

#Preview("整合篩選 sheet (搜尋食)") {
    filterSheetPreview(OrderFilterPreviewFixtures().makeSheet(searchText: "食"))
}

#endif
