//
//  OrderFilterSheetContent.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedPresentation
import Foundation

/// 篩選面板的暫存內容，按下套用才改變清單
struct OrderFilterSheetContent: Equatable, Sendable {

    // MARK: - Properties

    /// 暫存的日期區間
    let datePeriod: OrderDatePeriod

    /// 暫存的類別；空集合代表全部
    let selectedCategories: Set<String>

    /// 暫存的付款方式；`nil` 代表全部
    let selectedPaymentMethod: String?

    /// 搜尋類別的文字
    let searchText: String

    /// 依搜尋與展開狀態整理好的類別
    let categoryGroups: [OrderCategoryGroups.Display]

    /// 暫存內容是否有任一項不是全部
    let hasActiveFilters: Bool

    /// 暫存內容是否和清單目前的條件不同；不同時不能直接滑掉面板
    let hasUnappliedChanges: Bool

    /// 是否詢問要不要捨棄修改
    let isDiscardConfirmationPresented: Bool
}

// MARK: - Init

extension OrderFilterSheetContent {

    /// 由共用模組的篩選面板建立
    ///
    /// - Parameter sheet: 共用模組的篩選面板
    init(_ sheet: SharedPresentation.orderlist.OrderListFilterSheet) {
        self.init(
            datePeriod: OrderDatePeriod(sheet.datePeriod),
            selectedCategories: sheet.selectedCategories,
            selectedPaymentMethod: sheet.selectedPaymentMethod,
            searchText: sheet.searchText,
            categoryGroups: sheet.categoryGroups.map { OrderCategoryGroups.Display($0) },
            hasActiveFilters: sheet.hasActiveFilters,
            hasUnappliedChanges: sheet.hasUnappliedChanges,
            isDiscardConfirmationPresented: sheet.isDiscardConfirmationShown
        )
    }
}

// MARK: - Identifiable

extension OrderFilterSheetContent: Identifiable {

    /// 同一時間只有一個面板，內容改變後仍是同一個
    var id: String {
        "orderFilterSheet"
    }
}
