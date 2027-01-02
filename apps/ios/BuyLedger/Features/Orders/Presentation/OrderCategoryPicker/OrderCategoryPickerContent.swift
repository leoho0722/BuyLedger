//
//  OrderCategoryPickerContent.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedPresentation
import Foundation

/// 類別選擇器的暫存內容，按下完成才改變清單
struct OrderCategoryPickerContent: Equatable, Sendable {

    // MARK: - Properties

    /// 暫存的類別；空集合代表全部
    let selectedCategories: Set<String>

    /// 搜尋類別的文字
    let searchText: String

    /// 依搜尋與展開狀態整理好的類別
    let categoryGroups: [OrderCategoryGroups.Display]

    /// 暫存內容是否和清單目前的條件不同；不同時不能直接滑掉選擇器
    let hasUnappliedChanges: Bool

    /// 是否詢問要不要捨棄修改
    let isDiscardConfirmationPresented: Bool
}

// MARK: - Init

extension OrderCategoryPickerContent {

    /// 由共用模組的類別選擇器建立
    ///
    /// - Parameter picker: 共用模組的類別選擇器
    init(_ picker: SharedPresentation.orderlist.OrderListCategoryPicker) {
        self.init(
            selectedCategories: picker.selectedCategories,
            searchText: picker.searchText,
            categoryGroups: picker.categoryGroups.map { OrderCategoryGroups.Display($0) },
            hasUnappliedChanges: picker.hasUnappliedChanges,
            isDiscardConfirmationPresented: picker.isDiscardConfirmationShown
        )
    }
}

// MARK: - Identifiable

extension OrderCategoryPickerContent: Identifiable {

    /// 同一時間只有一個選擇器，內容改變後仍是同一個
    var id: String {
        "orderCategoryPicker"
    }
}
