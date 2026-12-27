//
//  ColdBackupRetention.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import Foundation
import OSLog

/// 切換滿一段時間之後，刪掉原始備份以外的冷備份；原始備份與移開保留的共用資料庫不在清理範圍
struct ColdBackupRetention: Sendable {

    // MARK: - Properties

    /// 切換並停止寫回 SwiftData 之後，冷備份保留的天數
    static let retainedDayCount = 30

    /// 冷備份的讀寫；測試把資料只放在記憶體時為 `nil`，沒有備份可以清理
    let backup: MigrationColdBackup?

    /// 取得目前時間
    let now: @Sendable () -> Date
}

// MARK: - Internal Method

extension ColdBackupRetention {

    /// 刪掉已經過期的冷備份，刪不掉時留到下次啟動
    ///
    /// - Parameter state: 狀態檔的內容；沒有切換過時全部保留
    func removeExpiredBackups(state: MigrationState) {
        guard let backup, isExpired(state) else {
            return
        }

        do throws(MigrationBackupError) {
            try backup.removeReplaceableBackups()
        } catch {
            AppLogger.persistence.error("沒有刪掉過期的冷備份：\(String(describing: error))")
        }
    }
}

// MARK: - Private Method

private extension ColdBackupRetention {

    /// 從切換與停止寫回之中較晚的時間起算，是否已經滿保留的天數
    ///
    /// - Parameter state: 狀態檔的內容
    /// - Returns: 已經滿時為 `true`；沒有切換過，或裝置時間早於紀錄時為 `false`
    func isExpired(_ state: MigrationState) -> Bool {
        guard let switchedAt = state.switchedAt else {
            return false
        }
        let startTime = max(switchedAt, state.retirement?.writeBackStoppedAt ?? switchedAt)
        let retainedMilliseconds = Int64(Self.retainedDayCount) * 24 * 60 * 60 * 1_000
        return EpochMilliseconds(now()).value - startTime.value >= retainedMilliseconds
    }
}
