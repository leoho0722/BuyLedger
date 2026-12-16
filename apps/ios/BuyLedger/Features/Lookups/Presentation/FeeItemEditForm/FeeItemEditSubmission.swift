//
//  FeeItemEditSubmission.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/11/18.
//

/// 費用項目表單通過預檢後交給費用項目管理的內容
struct FeeItemEditSubmission: Equatable, Sendable {

    // MARK: - Properties

    /// 編輯前的費用項目名稱，新增時為 `nil`
    let originalName: String?

    /// 去除前後空白後的費用項目設定，比例已存為小數
    let item: FeeItemInfo

    /// 新名稱與既有費用項目撞名時的處理方式，沒有撞名時為拒絕
    let collision: FeeItemCollisionPolicy
}
