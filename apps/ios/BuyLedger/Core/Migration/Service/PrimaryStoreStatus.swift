//
//  PrimaryStoreStatus.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/24.
//

/// 目前以哪一個資料庫為主，以及之後能不能換回前一個版本
struct PrimaryStoreStatus: Equatable, Sendable {

    // MARK: - Properties

    /// 先寫入並負責讀取的資料庫
    let store: MigrationPrimaryStore

    /// 改以共用資料庫為主的時間；以 SwiftData 為主，或讀不到紀錄時為 `nil`
    var switchedAt: EpochMilliseconds?

    /// 把寫入寫回 SwiftData 的狀況，以 SwiftData 為主時為 `nil`
    var writeBack: WriteBack?
}

// MARK: - Nested Types

extension PrimaryStoreStatus {

    /// 以共用資料庫為主時，把寫入寫回 SwiftData 的狀況
    enum WriteBack: Equatable, Sendable {

        /// 每次寫入都會寫回
        case active

        /// 對齊沒有成功或中斷太多次，已經停止寫回
        case stopped

        /// SwiftData 打不開，這次啟動不寫回
        case unavailable
    }
}

// MARK: - Computed Properties

extension PrimaryStoreStatus {

    /// 能不能換回前一個版本；寫回停下時 SwiftData 沒有最新的資料，不能換回
    var isRollbackAvailable: Bool {
        switch writeBack {
        case .active, nil:
            true

        case .stopped, .unavailable:
            false
        }
    }
}
