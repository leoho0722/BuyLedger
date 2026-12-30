//
//  OrderFilterPreviewFixtures.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/10/9.
//

import Foundation

#if DEBUG

/// 篩選面板與類別選擇器的 Preview 與畫面快照使用的固定內容
enum OrderFilterPreviewFixtures {

    // MARK: - Properties

    /// 付款方式選單的選項
    static let paymentMethods = ["信用卡", "現金", "銀行轉帳", "貨到付款"]

    /// 開團中的類別
    private static let ongoingCategories = ["美妝", "3C", "零食"]

    /// 已收單的類別，包含一個很長的名稱
    private static let closedCategories = [
        "精品",
        "食品",
        "保健",
        "書籍",
        "aespa Lemonade QQ 音樂限定禮包",
    ]
}

// MARK: - Internal Method

extension OrderFilterPreviewFixtures {

    /// 建立篩選面板的暫存內容，和清單已套用的條件相同
    ///
    /// - Parameters:
    ///   - datePeriod: 暫存的日期區間
    ///   - categories: 暫存的類別
    ///   - paymentMethod: 暫存的付款方式
    ///   - searchText: 搜尋類別的文字
    /// - Returns: 帶有兩組類別的暫存內容
    static func makeSheet(
        datePeriod: OrderDatePeriod = .all,
        categories: Set<String> = [],
        paymentMethod: String? = nil,
        searchText: String = ""
    ) -> OrderFilterSheetContent {
        OrderFilterSheetContent(
            datePeriod: datePeriod,
            selectedCategories: categories,
            selectedPaymentMethod: paymentMethod,
            searchText: searchText,
            categoryGroups: makeGroups(selected: categories, searchText: searchText),
            hasActiveFilters: datePeriod != .all || !categories.isEmpty || paymentMethod != nil,
            hasUnappliedChanges: false,
            isDiscardConfirmationPresented: false
        )
    }

    /// 建立類別選擇器的暫存內容，和清單已套用的類別相同
    ///
    /// - Parameter categories: 暫存的類別
    /// - Returns: 帶有兩組類別的暫存內容
    static func makePicker(categories: Set<String> = []) -> OrderCategoryPickerContent {
        OrderCategoryPickerContent(
            selectedCategories: categories,
            searchText: "",
            categoryGroups: makeGroups(selected: categories, searchText: ""),
            hasUnappliedChanges: false,
            isDiscardConfirmationPresented: false
        )
    }

    /// 建立開著篩選面板的清單
    ///
    /// - Parameter filterSheet: 面板的暫存內容
    /// - Returns: 有四種付款方式可以選的清單
    static func makeViewState(filterSheet: OrderFilterSheetContent) -> OrderListViewState {
        .makeSample(availablePaymentMethods: paymentMethods, filterSheet: filterSheet)
    }
}

// MARK: - Private Method

private extension OrderFilterPreviewFixtures {

    /// 建立開團中與已收單兩組類別；搜尋中兩組都展開，否則已收單只在有勾選的類別時展開
    ///
    /// - Parameters:
    ///   - selected: 勾選的類別
    ///   - searchText: 搜尋類別的文字
    /// - Returns: 有符合類別的分組
    static func makeGroups(
        selected: Set<String>,
        searchText: String
    ) -> [OrderCategoryGroups.Display] {
        let groups: [(kind: OrderCategoryGroups.Kind, categories: [String])] = [
            (.ongoing, ongoingCategories),
            (.closed, closedCategories),
        ]
        return groups.compactMap { kind, categories in
            let matches = categories
                .filter { searchText.isEmpty || $0.localizedStandardContains(searchText) }
                .sorted { $0.localizedStandardCompare($1) == .orderedAscending }
            guard !matches.isEmpty else {
                return nil
            }
            let isExpanded = !searchText.isEmpty
                || kind == .ongoing
                || !selected.isDisjoint(with: categories)
            return OrderCategoryGroups.Display(
                kind: kind,
                visibleCategories: isExpanded ? matches : [],
                displayedCount: matches.count,
                selectedCount: categories.count { selected.contains($0) },
                isExpanded: isExpanded
            )
        }
    }
}

#endif
