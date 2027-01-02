//
//  LegacyStoreRetirement+Shared.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedMigration

/// 和共用模組的退役紀錄互相轉換
extension LegacyStoreRetirement {

    /// 由共用資料庫記錄的時間轉換
    ///
    /// - Parameter retirement: 共用模組讀出的退役紀錄
    init(_ retirement: SharedMigration.LegacyStoreRetirement) {
        self.init(
            writeBackStoppedAt: EpochMilliseconds(retirement.writeBackStoppedAtEpochMillis),
            retiredAt: EpochMilliseconds(retirement.legacyStoreRetiredAtEpochMillis),
            dataThrough: EpochMilliseconds(retirement.legacyDataThroughEpochMillis)
        )
    }

    /// 交給共用模組寫入的退役紀錄
    var sharedRetirement: SharedMigration.LegacyStoreRetirement {
        SharedMigration.LegacyStoreRetirement(
            writeBackStoppedAtEpochMillis: writeBackStoppedAt.value,
            legacyStoreRetiredAtEpochMillis: retiredAt.value,
            legacyDataThroughEpochMillis: dataThrough.value
        )
    }
}
