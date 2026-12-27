//
//  MigrationStateStore+TestSupport.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

@testable import BuyLedger

extension MigrationStateStore {

    /// 記錄剛確認兩邊相同時的切換，SwiftData 的資料截至切換的時間
    ///
    /// - Parameter time: 切換的時間
    /// - Throws: 不能切換或寫檔失敗時丟出 `MigrationStateError`
    func recordSwitch(at time: EpochMilliseconds) throws(MigrationStateError) {
        try recordSwitch(at: time, legacyDataThrough: time)
    }
}
