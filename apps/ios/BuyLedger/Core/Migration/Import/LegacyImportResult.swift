//
//  LegacyImportResult.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/24.
//

/// 一次匯入結束時的內容，不含姓名、備註、金額與名稱
struct LegacyImportResult: Equatable, Sendable {

    /// 匯入的結果
    let outcome: LegacyImportOutcome

    /// 讀出的每一種紀錄的筆數；沒有讀出帳本時是空的
    let recordCounts: [DatasetEntity: Int]

    /// 匯入前掃描到的問題
    let findings: [LegacyLedgerFinding]
}
