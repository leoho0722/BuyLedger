//
//  MigrationReport.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/24.
//

/// 遷移狀態頁顯示的內容，不含姓名、備註、金額與名稱
struct MigrationReport: Equatable, Sendable {

    /// SwiftData 每一種紀錄的筆數，讀不出來時為 `nil`
    let legacyRecordCounts: [DatasetEntity: Int]?

    /// 共用資料庫記錄的遷移狀態，還沒有共用資料庫或讀不出來時為 `nil`
    let ledger: SharedLedgerStatus?
}
