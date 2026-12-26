//
//  LaunchLedger.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerShared

/// 接好資料遷移之後的共用資料庫，以及依它組成的操作；每次啟動只有一份
struct LaunchLedger: Sendable {

    // MARK: - Properties

    /// App 的共用物件
    let environment: KotlinReference<SharedEnvironment>

    /// 資料遷移的操作
    let migrationService: MigrationService

    /// 讀不出一筆訂單的照片時，要求由另一個資料庫補回
    let requestPhotoRepair: LedgerMirroring.RequestPhotoRepair

    /// 第一個畫面使用的關卡
    let initialGate: MigrationStatus.LaunchGate

    /// 更新支援幣別清單的操作
    let currencyMetadataService: CurrencyMetadataService
}
