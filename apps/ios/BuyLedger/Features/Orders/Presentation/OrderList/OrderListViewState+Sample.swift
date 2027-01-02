//
//  OrderListViewState+Sample.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import Foundation

#if DEBUG

// MARK: - Nested Types

private extension OrderListViewState {

    /// 由範例訂單組出清單的區段與付款方式選項
    struct SampleContent {

        /// 範例訂單，由新到舊
        let orders: [LedgerOrder]

        /// 判斷「今天」「昨天」與同年的時間
        let now: Date

        /// 分組與比較日期使用的行事曆，包含時區
        let calendar: Calendar

        /// 建立範例清單的內容
        ///
        /// - Parameters:
        ///   - orders: 範例訂單，由新到舊
        ///   - now: 判斷「今天」「昨天」與同年的時間
        ///   - timeZone: 分組採用的時區
        init(orders: [LedgerOrder], now: Date, timeZone: TimeZone) {
            var calendar = Calendar(identifier: .gregorian)
            calendar.timeZone = timeZone
            self.orders = orders
            self.now = now
            self.calendar = calendar
        }

        /// 訂單使用的付款方式，不重複且依名稱排序
        var paymentMethods: [String] {
            Set(orders.map(\.paymentMethod))
                .filter { !$0.isEmpty }
                .sorted { $0.localizedStandardCompare($1) == .orderedAscending }
        }

        /// 由新到舊的日期區段，同一天的訂單保留傳入的順序
        var sections: [OrderListDateSection] {
            Dictionary(grouping: orders) { calendar.startOfDay(for: $0.date) }
                .sorted { $0.key > $1.key }
                .map { day, orders in
                    OrderListDateSection(
                        id: day,
                        title: title(of: day),
                        items: orders.map { OrderListItem(sample: $0) }
                    )
                }
        }

        /// 決定區段的標題內容
        ///
        /// - Parameter day: 區段當天的起始時刻
        /// - Returns: 區段標題的內容
        private func title(of day: Date) -> OrderDateSectionTitle {
            let today = calendar.startOfDay(for: now)
            if day == today {
                return .today
            }
            if day == calendar.date(byAdding: .day, value: -1, to: today) {
                return .yesterday
            }
            return calendar.isDate(day, equalTo: now, toGranularity: .year)
                ? .sameYear(day)
                : .otherYear(day)
        }
    }
}

// MARK: - Computed Properties

extension OrderListViewState {

    /// Preview 使用的固定清單，列出全部範例訂單
    static var sample: OrderListViewState {
        makeSample(orders: SampleLedger().orders)
    }
}

// MARK: - Internal Method

extension OrderListViewState {

    /// 建立 Preview、畫面快照與測試使用的固定內容，沒有指定的欄位和剛讀完的清單相同
    ///
    /// 清單照 `orders` 列出，不套用篩選條件；類別入口由 `orders` 決定
    ///
    /// - Parameters:
    ///   - orders: 列出的訂單，由新到舊
    ///   - now: 判斷「今天」「昨天」與同年的時間
    ///   - timeZone: 日期分組採用的時區
    ///   - loadState: 讀取訂單的進度
    ///   - isFilterResultPending: 篩選結果是否還沒依最新的訂單整理好
    ///   - searchText: 搜尋文字
    ///   - statusFilter: 只列出的狀態
    ///   - datePeriod: 只列出的日期區間
    ///   - selectedCategories: 只列出的類別
    ///   - selectedPaymentMethod: 只列出的付款方式
    ///   - availablePaymentMethods: 付款方式選單的選項；`nil` 時由 `orders` 決定
    ///   - isSelecting: 是否在多選模式
    ///   - selectedOrderIDs: 勾選的訂單編號
    ///   - filterSheet: 篩選面板的內容
    ///   - categoryPicker: 類別選擇器的內容
    ///   - deleteConfirmation: 等待確認刪除的訂單
    ///   - notice: 要告知使用者的事
    ///   - isAISummaryDisabledAlertPresented: 是否提示 AI 摘要還沒啟用
    /// - Returns: 固定內容
    static func makeSample(
        orders: [LedgerOrder] = [],
        now: Date = Date(timeIntervalSince1970: 1_777_507_200),
        timeZone: TimeZone = .gmt,
        loadState: OrdersLoadState = .loaded,
        isFilterResultPending: Bool = false,
        searchText: String = "",
        statusFilter: OrderStatusFilter = .all,
        datePeriod: OrderDatePeriod = .all,
        selectedCategories: Set<String> = [],
        selectedPaymentMethod: String? = nil,
        availablePaymentMethods: [String]? = nil,
        isSelecting: Bool = false,
        selectedOrderIDs: Set<LedgerOrder.ID> = [],
        filterSheet: OrderFilterSheetContent? = nil,
        categoryPicker: OrderCategoryPickerContent? = nil,
        deleteConfirmation: OrderListDeleteConfirmation? = nil,
        notice: OrderListNotice? = nil,
        isAISummaryDisabledAlertPresented: Bool = false
    ) -> OrderListViewState {
        let content = SampleContent(orders: orders, now: now, timeZone: timeZone)
        return OrderListViewState(
            searchText: searchText,
            statusFilter: statusFilter,
            statusFilterOptions: [OrderStatusFilter.all] + OrderStatus.allCases
                .filter { $0 != .cancelled }
                .map { OrderStatusFilter.status($0) },
            datePeriod: datePeriod,
            selectedCategories: selectedCategories,
            selectedPaymentMethod: selectedPaymentMethod,
            hasActiveFilters: datePeriod != .all
                || !selectedCategories.isEmpty
                || selectedPaymentMethod != nil,
            availablePaymentMethods: availablePaymentMethods ?? content.paymentMethods,
            hasAvailableCategories: orders.contains { !$0.categories.isEmpty },
            hasOrders: !orders.isEmpty,
            loadState: loadState,
            isFilterResultPending: isFilterResultPending,
            sections: content.sections,
            timeZone: timeZone,
            isSelecting: isSelecting,
            selectedOrderIDs: selectedOrderIDs,
            isAllSelected: !orders.isEmpty
                && orders.allSatisfy { selectedOrderIDs.contains($0.id) },
            batchTargetStatuses: OrderStatus.allCases.filter { $0 != .merged },
            filterSheet: filterSheet,
            categoryPicker: categoryPicker,
            deleteConfirmation: deleteConfirmation,
            notice: notice,
            isAISummaryDisabledAlertPresented: isAISummaryDisabledAlertPresented
        )
    }
}

#endif
