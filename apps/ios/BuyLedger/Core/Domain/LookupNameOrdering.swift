//
//  LookupNameOrdering.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/11/18.
//

import Foundation

/// 主檔名稱的排序規則，主檔清單、成本圖表與分析頁共用，依在地化排序且數字依數值比較
enum LookupNameOrdering {

}

// MARK: - Internal Method

extension LookupNameOrdering {

    /// 判斷名稱 `lhs` 是否應排在 `rhs` 之前，比較依 `localizedStandardCompare` 的在地化自然排序
    ///
    /// - Parameters:
    ///   - lhs: 前面的名稱
    ///   - rhs: 後面的名稱
    /// - Returns: `lhs` 應排在 `rhs` 之前時為 `true`
    /// - Note: 比較依目前語系，與主檔清單現行排序一致；單元測試計畫鎖定 zh-Hant
    static func areInIncreasingOrder(_ lhs: String, _ rhs: String) -> Bool {
        lhs.localizedStandardCompare(rhs) == .orderedAscending
    }
}
