//
//  LookupNameOrdering.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/11/18.
//

import Foundation

/// 名稱的排序規則，主檔清單、成本圖表、分析頁與客戶名單共用，依在地化排序且數字依數值比較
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
    /// - Note: 比較依目前語系，單元測試計畫鎖定 zh-Hant；在地化排序視為相同時改依 Unicode 純量值，
    ///   不同的名稱一定分得出先後，由字典分組而來的項目才有固定順序
    static func areInIncreasingOrder(_ lhs: String, _ rhs: String) -> Bool {
        switch lhs.localizedStandardCompare(rhs) {
        case .orderedAscending:
            return true

        case .orderedDescending:
            return false

        case .orderedSame:
            return lhs.unicodeScalars.lexicographicallyPrecedes(rhs.unicodeScalars)
        }
    }
}
