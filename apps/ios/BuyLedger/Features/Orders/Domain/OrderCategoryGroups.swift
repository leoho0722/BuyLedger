//
//  OrderCategoryGroups.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/10/18.
//

import Foundation

/// 篩選面板與類別選擇器依開團活動分組的類別，分組與搜尋由共用模組計算
enum OrderCategoryGroups {

}

// MARK: - Nested Types

extension OrderCategoryGroups {

    /// 類別所屬的開團活動分組種類
    enum Kind: String, CaseIterable, Equatable, Hashable, Sendable, Identifiable {

        /// 開團進行中
        case ongoing

        /// 已收單
        case closed

        /// 唯一識別值
        var id: Self {
            self
        }
    }

    /// 供畫面呈現與無障礙讀取的分組顯示資料
    struct Display: Equatable, Hashable, Sendable, Identifiable {

        /// 組別種類
        let kind: Kind

        /// 目前可見的類別清單，收合時為空陣列
        let visibleCategories: [String]

        /// 該組符合條件的類別數量 (顯示數)
        let displayedCount: Int

        /// 該組已選取的類別數量，包含搜尋時隱藏的已選取類別
        let selectedCount: Int

        /// 該組在畫面上是否呈現為展開
        let isExpanded: Bool

        /// 唯一識別值
        var id: Kind {
            kind
        }
    }
}
