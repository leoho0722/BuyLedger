//
//  PrimaryLedgerStore.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/24.
//

/// 這個版本以哪一個資料庫為主
enum PrimaryLedgerStore {

    // MARK: - Properties

    /// 要當作主要來源的資料庫；改回 SwiftData 的版本啟動時會先把共用資料庫的資料寫回去
    static let current = MigrationPrimaryStore.swiftData
}
