//
//  OrderSourceEditSubmission.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/11/18.
//

/// 訂單來源表單通過預檢後交給訂單來源管理寫入的內容
struct OrderSourceEditSubmission: Equatable, Sendable {

    // MARK: - Properties

    /// 編輯前的訂單來源名稱
    let originalName: String

    /// 去除前後空白後的訂單來源與整份設定，比例已存為小數
    let edited: OrderSourceInfo

    /// 新名稱與既有訂單來源撞名時的處理方式，沒有撞名時為拒絕
    let collision: OrderSourceCollisionPolicy
}
