//
//  MigrationReport.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/24.
//

/// 遷移狀態頁顯示的內容，不含姓名、備註、金額、名稱與檔案路徑
struct MigrationReport: Equatable, Sendable {

    /// SwiftData 目前每一種紀錄的筆數；這次啟動沒有開啟它，或讀不出來時為 `nil`
    let legacyRecordCounts: [DatasetEntity: Int]?

    /// 共用資料庫的讀取結果，分得出還沒有建立與讀不出來
    let ledger: SharedLedgerAccess

    /// 改以共用資料庫為主的時間；還沒切換，或狀態檔沒有記錄時為 `nil`
    var switchedAt: EpochMilliseconds?

    /// SwiftData 退役的紀錄；還沒退役，或之後又改回以它為主時為 `nil`
    var retirement: LegacyStoreRetirement?

    /// 移開保留的共用資料庫，越晚移開的越前面；讀不到目錄時為 `nil`
    var movedAsideLedgers: [MovedAsideLedger]? = []
}
