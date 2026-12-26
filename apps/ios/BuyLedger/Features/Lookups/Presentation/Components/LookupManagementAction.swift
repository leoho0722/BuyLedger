//
//  LookupManagementAction.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

/// 主檔管理的表單與提示共有的操作，由各管理畫面轉成自己的意圖
enum LookupManagementAction: Equatable, Sendable {

    /// 使用者按取消，或以手勢關閉表單
    case formCancelTapped

    /// 使用者送出表單
    case formSaveTapped

    /// 使用者確認捨棄表單的變更
    case discardConfirmed

    /// 使用者選擇繼續編輯表單
    case discardCancelled

    /// 使用者確認刪除
    case deletionConfirmed

    /// 使用者取消刪除
    case deletionCancelled

    /// 使用者關閉失敗通知
    case noticeDismissed
}
