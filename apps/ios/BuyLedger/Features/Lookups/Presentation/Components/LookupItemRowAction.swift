//
//  LookupItemRowAction.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/11/18.
//

/// 主檔列表每一列的主要動作種類，互斥二選一，由管理畫面決定後交給 `LookupItemList`
enum LookupItemRowAction: CaseIterable, Equatable, Sendable {

    /// 編輯項目，列的編輯入口顯示為編輯
    case edit

    /// 重新命名項目，列的編輯入口顯示為重新命名
    case rename
}
