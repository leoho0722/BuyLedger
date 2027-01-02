//
//  MigrationTestValues.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2027/1/1.
//

import Foundation

/// 遷移測試共用的啟動時間與 App 版本，`MigrationTestDevice` 也使用同一組值
struct MigrationTestValues {

    // MARK: - Properties

    /// 啟動的時間，目錄名上是 `20261224T093015123Z`
    let launchTime = Date(timeIntervalSince1970: 1_798_104_615.123)

    /// 切換的時間，在 `launchTime` 的一小時後
    let switchTime = Date(timeIntervalSince1970: 1_798_108_215.123)

    /// 隔天啟動的時間，在 `launchTime` 的 24 小時後；目錄名上是 `20261225T093015123Z`
    let nextDayTime = Date(timeIntervalSince1970: 1_798_191_015.123)

    /// 每次啟動使用的 App 版本，也寫進狀態檔
    let appVersion = "3.0.0 (1)"
}
