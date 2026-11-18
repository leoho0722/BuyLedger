//
//  LookupItemRename.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/9/24.
//

import Foundation

/// 一次主檔改名的舊名稱與新名稱
struct LookupItemRename: Equatable, Sendable {

    // MARK: - Properties

    /// 尚未更改的主檔名稱
    let oldName: String

    /// 新的主檔名稱，可能含前後空白，寫入前以 `normalizedNewName` 正規化
    let newName: String
}

// MARK: - Computed Properties

extension LookupItemRename {

    /// 去除前後空白的新名稱；新名稱為空白或與 `oldName` 相同時為 `nil`，表示這次改名不需要執行
    var normalizedNewName: String? {
        let normalizedName = newName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !normalizedName.isEmpty, normalizedName != oldName else {
            return nil
        }
        return normalizedName
    }
}
