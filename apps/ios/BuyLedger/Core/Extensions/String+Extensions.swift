//
//  String+Extensions.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/24.
//

import Foundation

// MARK: - Internal Method

extension String {

    /// 依名稱的排序規則判斷是否排在另一個名稱之前，比較依 `localizedStandardCompare` 的在地化自然排序
    ///
    /// - Parameter other: 另一個名稱
    /// - Returns: 排在前面時為 `true`
    /// - Note: 規則和共用模組的 `LookupNameOrdering` 相同。比較依目前語系，單元測試計畫鎖定 zh-Hant；
    ///   在地化排序視為相同時改依 Unicode 純量值，不同的名稱一定分得出先後
    func precedesInNameOrder(_ other: String) -> Bool {
        switch localizedStandardCompare(other) {
        case .orderedAscending:
            return true

        case .orderedDescending:
            return false

        case .orderedSame:
            return unicodeScalars.lexicographicallyPrecedes(other.unicodeScalars)
        }
    }
}
