//
//  String+Extensions.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/24.
//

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
}
