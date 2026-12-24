//
//  MigrationRuntime.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/24.
//

/// 一次啟動使用的遷移物件，兩者共用同一個寫入協調者與狀態檔
struct MigrationRuntime: Sendable {

    // MARK: - Properties

    /// 遷移服務
    let service: MigrationService

    /// 三個資料庫 Service 在共用資料庫重做寫入的方式
    let mirroring: LedgerMirroring

    /// 第一個畫面使用的關卡
    let initialGate: MigrationStatus.LaunchGate
}
