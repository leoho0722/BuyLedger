//
//  LookupRenameOutcome.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/11/18.
//

import Foundation

/// 改名寫入成功的結果，管理 Feature 據此更新目錄並通知上層
struct LookupRenameOutcome: Equatable, Sendable {

    // MARK: - Properties

    /// 送出寫入的新舊名稱；新名稱未必已正規化，沒有實際寫入時也照樣帶回
    let rename: LookupItemRename

    /// 同一筆交易結尾讀出的完整目錄；沒有實際寫入時為 `nil`
    let catalog: LookupCatalog?
}
