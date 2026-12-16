//
//  LookupCatalogReadResult.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/11/17.
//

import Foundation

/// 單次讀取主檔目錄的結果，目錄與讀取失敗的種類一起回傳
struct LookupCatalogReadResult: Equatable, Sendable {

    // MARK: - Properties

    /// 讀出的目錄，讀取失敗的種類為空清單，呼叫端不可採用
    let catalog: LookupCatalog

    /// 讀取失敗的種類，呼叫端保留這些種類原本的值
    let failedKinds: Set<LookupCatalogKind>
}
