//
//  String+Extensions.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/24.
//

import Foundation

// MARK: - Internal Method

extension String {

    /// 依 UTF-8 位元組判斷是否排在另一個字串之前，結果不受語系影響
    ///
    /// - Parameter other: 另一個字串
    /// - Returns: 排在前面時為 `true`
    /// - Note: `<` 會先把字串轉成 Unicode 的標準形式再比較，順序和資料庫的位元組排序不同
    func precedesInUTF8(_ other: String) -> Bool {
        utf8.lexicographicallyPrecedes(other.utf8)
    }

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
