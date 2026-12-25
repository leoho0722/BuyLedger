//
//  OrderListViewState.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedPresentation
import Foundation

/// 訂單清單顯示的值，由共用模組的訂單清單狀態對映
struct OrderListViewState: SharedViewState, Sendable {

    // MARK: - Properties

    /// 搜尋文字；宣告在第一個，每次按鍵都不同，比較相等時不必比到清單
    let searchText: String

    /// 只列出這個狀態的訂單
    let statusFilter: OrderStatusFilter

    /// 狀態膠囊依序列出的選項，第一個是全部
    let statusFilterOptions: [OrderStatusFilter]

    /// 只列出這段日期的訂單
    let datePeriod: OrderDatePeriod

    /// 只列出這些類別的訂單；空集合代表全部
    let selectedCategories: Set<String>

    /// 只列出這個付款方式的訂單；`nil` 代表全部
    let selectedPaymentMethod: String?

    /// 日期、類別與付款方式是否有任一項不是全部
    let hasActiveFilters: Bool

    /// 付款方式選單的選項
    let availablePaymentMethods: [String]

    /// 是否顯示類別篩選的入口
    let hasAvailableCategories: Bool

    /// 帳本是否有任何訂單；沒有時不能進入多選模式
    let hasOrders: Bool

    /// 讀取訂單的進度
    let loadState: OrdersLoadState

    /// 篩選結果是否還沒依最新的訂單整理好，這時 `sections` 是之前的結果
    let isFilterResultPending: Bool

    /// 符合篩選的訂單依日期分組，由新到舊
    let sections: [OrderListDateSection]

    /// 日期分組採用的時區；還沒讀到訂單，或系統不認得時為 `nil`
    let timeZone: TimeZone?

    /// 是否在多選模式
    let isSelecting: Bool

    /// 勾選的訂單編號，包含目前被篩掉的
    let selectedOrderIDs: Set<LedgerOrder.ID>

    /// 列出的訂單是否全部勾選；沒有列出任何訂單時為 `false`
    let isAllSelected: Bool

    /// 批次改狀態可以選的狀態
    let batchTargetStatuses: [OrderStatus]

    /// 篩選面板的內容；沒有開啟時為 `nil`
    let filterSheet: OrderFilterSheetContent?

    /// 類別選擇器的內容；沒有開啟時為 `nil`
    let categoryPicker: OrderCategoryPickerContent?

    /// 等待使用者確認刪除的訂單；沒有時為 `nil`
    let deleteConfirmation: OrderListDeleteConfirmation?

    /// 要告知使用者的事；沒有時為 `nil`
    let notice: OrderListNotice?

    /// 是否提示 AI 摘要還沒啟用
    let isAISummaryDisabledAlertPresented: Bool
}

// MARK: - Init

extension OrderListViewState {

    /// 由共用模組的訂單清單狀態建立，不沿用之前對映過的列
    ///
    /// - Parameters:
    ///   - state: 共用模組的訂單清單狀態
    ///   - reader: 讀取以字串交出的值
    @MainActor
    init(_ state: SharedPresentation.orderlist.OrderListState, reader: SharedFieldReader) {
        self.init(state, reader: reader, rows: RowCache())
    }

    /// 由共用模組的訂單清單狀態建立，沿用對映過的列
    ///
    /// - Parameters:
    ///   - state: 共用模組的訂單清單狀態
    ///   - reader: 讀取以字串交出的值
    ///   - rows: 對映過的列，同一個 Store 每次都傳入同一個
    @MainActor
    init(
        _ state: SharedPresentation.orderlist.OrderListState,
        reader: SharedFieldReader,
        rows: RowCache
    ) {
        rows.prepare(for: state.rowsGeneration)
        let options = state.options
        self.init(
            searchText: state.searchText,
            statusFilter: OrderStatusFilter(state.statusFilter.map { OrderStatus($0) }),
            statusFilterOptions: [OrderStatusFilter.all] + state.statusFilterOptions.map {
                OrderStatusFilter.status(OrderStatus($0.status))
            },
            datePeriod: OrderDatePeriod(state.datePeriod),
            selectedCategories: state.selectedCategories,
            selectedPaymentMethod: state.selectedPaymentMethod,
            hasActiveFilters: state.hasActiveFilters,
            availablePaymentMethods: options.availablePaymentMethods,
            hasAvailableCategories: options.hasAvailableCategories,
            hasOrders: options.hasOrders,
            loadState: OrdersLoadState(state.loadState),
            isFilterResultPending: state.isFilterResultPending,
            sections: state.sections.map { section in
                OrderListDateSection(
                    section,
                    items: section.rows.map { row in
                        rows.value(for: row) { OrderListItem($0, reader: reader) }
                    }
                )
            },
            timeZone: state.timeZoneId.flatMap { reader.timeZone($0, field: "timeZoneId") },
            isSelecting: state.isSelecting,
            selectedOrderIDs: state.selectedOrderIds,
            isAllSelected: state.isAllSelected,
            batchTargetStatuses: state.batchTargetStatuses.map { OrderStatus($0.status) },
            filterSheet: state.filterSheet.map { OrderFilterSheetContent($0) },
            categoryPicker: state.categoryPicker.map { OrderCategoryPickerContent($0) },
            deleteConfirmation: state.deleteConfirmation.map { OrderListDeleteConfirmation($0) },
            notice: state.notice.map { OrderListNotice($0) },
            isAISummaryDisabledAlertPresented: state.isAiSummaryDisabledAlertShown
        )
    }
}

// MARK: - Nested Types

extension OrderListViewState {

    /// 對映過的列，以共用模組的列物件辨識
    typealias RowCache = SharedRowCache<
        SharedPresentation.orderlist.OrderListRow,
        OrderListItem
    >

    /// 清單的篩選面板與類別選擇器中可以取得鍵盤焦點的輸入欄
    enum FocusedField: Hashable, Sendable {

        /// 篩選面板的類別搜尋欄
        case filterCategorySearch

        /// 類別選擇器的搜尋欄
        case categoryPickerSearch
    }
}

// MARK: - Computed Properties

extension OrderListViewState {

    /// 列出的訂單，不分日期，順序和區段相同
    var items: [OrderListItem] {
        sections.flatMap(\.items)
    }

    /// 列出的訂單筆數
    var itemCount: Int {
        sections.reduce(0) { $0 + $1.items.count }
    }

    /// 是否已套用商品類別篩選
    var hasCategoryFilter: Bool {
        !selectedCategories.isEmpty
    }

    /// 是否已套用付款方式篩選
    var hasPaymentMethodFilter: Bool {
        selectedPaymentMethod != nil
    }

    /// 篩選面板、類別選擇器、刪除確認、通知或 AI 摘要提示其中一個正在呈現，或等前一個關閉後呈現
    var isPresentingModal: Bool {
        filterSheet != nil
            || categoryPicker != nil
            || deleteConfirmation != nil
            || notice != nil
            || isAISummaryDisabledAlertPresented
    }
}

// MARK: - Internal Method

extension OrderListViewState {

    /// 訂單是否符合目前的篩選條件而列在清單中
    ///
    /// - Parameter id: 訂單編號
    /// - Returns: 列在清單中時為 `true`
    func containsOrder(id: LedgerOrder.ID) -> Bool {
        sections.contains { section in
            section.items.contains { $0.id == id }
        }
    }

    /// 面板或選擇器關閉後，它的搜尋欄不再聚焦
    ///
    /// - Parameters:
    ///   - previous: 改變之前的畫面值
    ///   - current: 目前聚焦的輸入欄
    /// - Returns: 應該聚焦的輸入欄，`nil` 時收起鍵盤
    func resolvedFocus(
        from previous: OrderListViewState,
        current: FocusedField?
    ) -> FocusedField? {
        switch current {
        case .filterCategorySearch:
            return filterSheet == nil ? nil : current

        case .categoryPickerSearch:
            return categoryPicker == nil ? nil : current

        case nil:
            return nil
        }
    }
}
