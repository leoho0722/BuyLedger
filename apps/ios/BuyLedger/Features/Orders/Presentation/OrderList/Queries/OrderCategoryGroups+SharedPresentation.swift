//
//  OrderCategoryGroups+SharedPresentation.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedPresentation

// MARK: - Init

extension OrderCategoryGroups.Kind {

    /// 由共用模組的分組種類建立
    ///
    /// 列出每個種類、沒有 `default`，共用模組新增種類時編譯失敗
    ///
    /// - Parameter kind: 共用模組的分組種類
    init(_ kind: SharedPresentation.orderlist.OrderListCategoryGroupKind) {
        switch kind {
        case .ONGOING:
            self = .ongoing

        case .CLOSED:
            self = .closed
        }
    }
}

extension OrderCategoryGroups.Display {

    /// 由共用模組的類別分組建立
    ///
    /// - Parameter group: 共用模組的類別分組
    init(_ group: SharedPresentation.orderlist.OrderListCategoryGroup) {
        self.init(
            kind: OrderCategoryGroups.Kind(group.kind),
            visibleCategories: group.visibleCategories,
            displayedCount: Int(group.displayedCount),
            selectedCount: Int(group.selectedCount),
            isExpanded: group.isExpanded
        )
    }
}

// MARK: - Computed Properties

extension OrderCategoryGroups.Kind {

    /// 交給共用模組的分組種類
    var sharedCategoryGroupKind: SharedPresentation.orderlist.OrderListCategoryGroupKind {
        switch self {
        case .ongoing:
            .ONGOING

        case .closed:
            .CLOSED
        }
    }
}
