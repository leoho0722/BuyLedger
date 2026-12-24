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

    /// 共用資料庫的讀取結果，分得出還沒有建立與讀不出來
    let ledger: SharedLedgerAccess

    /// 目前以哪一個資料庫為主
    var primary = PrimaryStoreStatus(store: .swiftData)
}
