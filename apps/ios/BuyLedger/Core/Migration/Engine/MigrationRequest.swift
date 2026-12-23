//
//  MigrationRequest.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/23.
//

/// 可以交給遷移引擎執行的工作
enum MigrationRequest: Sendable {

    /// 啟動時讀取遷移狀態，並做完或開始移開不能使用的共用資料庫；根畫面出現之前執行
    case prepareLedger

    /// 前提成立時把 SwiftData 的資料匯入共用資料庫；每次啟動只執行一次
    case importLegacyStore

    /// 使用者要求重新檢查：不管之前失敗過幾次，再試一次
    case recheck
}
