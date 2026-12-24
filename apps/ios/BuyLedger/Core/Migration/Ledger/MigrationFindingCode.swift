//
//  MigrationFindingCode.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/24.
//

/// 匯入前的掃描以外，由 App 記錄的問題代碼；代碼保存在共用資料庫，不可以改名
enum MigrationFindingCode: String, CaseIterable, Sendable {

    /// 狀態檔不見了，由共用資料庫的紀錄重建
    case migrationStateMissing

    /// 同一次寫入在兩個資料庫的結果不同
    case shadowResultMismatch

    /// 不知道共用資料庫有沒有寫入
    case shadowResultUnknown
}
