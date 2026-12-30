//
//  OrderCategoryGridLayout.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/30.
//

import Foundation

/// 類別格子的欄數與切段計算
struct OrderCategoryGridLayout {

    // MARK: - Properties

    /// 單格的最小寬度
    let minimumCellWidth: CGFloat

    /// 格子之間的間距
    let spacing: CGFloat

    /// 是否為無障礙字級
    let isAccessibilitySize: Bool
}

// MARK: - Internal Method

extension OrderCategoryGridLayout {

    /// 依寬度、最小格寬與間距計算欄數，無障礙字級固定單欄
    ///
    /// - Parameter width: 列容器的可用寬度
    /// - Returns: 欄數，至少為 1
    func columnCount(width: CGFloat) -> Int {
        guard !isAccessibilitySize else {
            return 1
        }
        let step = minimumCellWidth + spacing
        guard step > 0 else {
            return 1
        }
        let fitting = ((width + spacing) / step).rounded(.down)
        guard fitting.isFinite else {
            return 1
        }
        return max(1, Int(fitting))
    }

    /// 將一組類別依欄數切段，最後一段補齊佔位格
    ///
    /// - Parameters:
    ///   - kind: 組別種類
    ///   - categories: 可見類別，依原順序排列
    ///   - columnCount: 欄數
    /// - Returns: 依序的段落，沒有類別時為空陣列
    func rows(
        kind: OrderCategoryGroups.Kind,
        categories: [String],
        columnCount: Int
    ) -> [OrderCategoryGrid.Row] {
        guard columnCount > 0 else {
            return []
        }
        var rows: [OrderCategoryGrid.Row] = []
        var start = 0
        while start < categories.count {
            let end = min(start + columnCount, categories.count)
            rows.append(
                OrderCategoryGrid.Row(
                    id: OrderCategoryGrid.RowID(kind: kind, index: rows.count),
                    categories: Array(categories[start..<end]),
                    placeholderCount: columnCount - (end - start)
                )
            )
            start = end
        }
        return rows
    }
}
