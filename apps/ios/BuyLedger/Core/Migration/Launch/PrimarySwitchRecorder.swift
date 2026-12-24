//
//  PrimarySwitchRecorder.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/24.
//

import Foundation

/// 把共用資料庫記為主要來源；寫進狀態檔是切換的唯一分界，之後中斷也會以它為主
struct PrimarySwitchRecorder: Sendable {

    // MARK: - Properties

    /// 遷移狀態檔
    let stateStore: MigrationStateStore

    /// 共用資料庫
    let ledger: SharedLedger

    /// 取得目前時間
    let now: @Sendable () -> Date
}

// MARK: - Internal Method

extension PrimarySwitchRecorder {

    /// 記下切換；時間晚於兩邊記錄的寫回時間，狀態檔遺失時才推斷得出共用資料庫有還沒寫回的資料
    ///
    /// - Returns: 切換的時間
    /// - Throws: 沒有可改寫的狀態檔或寫檔失敗時丟出 `MigrationStateError`
    @discardableResult
    func record() async throws(MigrationStateError) -> EpochMilliseconds {
        var landingTimes = [await ledger.status()?.landedAt]
        if case .established(let state) = stateStore.access {
            landingTimes.append(state.landedAt)
        }
        let switchedAt = EpochMilliseconds(now()).later(than: landingTimes.compactMap(\.self))
        try stateStore.recordSwitch(at: switchedAt)
        return switchedAt
    }
}
