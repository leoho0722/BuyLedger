//
//  MigrationRuntime.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/24.
//

/// 一次啟動使用的遷移物件
struct MigrationRuntime: Sendable {

    // MARK: - Properties

    /// 遷移服務
    let service: MigrationService

    /// 第一個畫面使用的關卡
    let initialGate: MigrationStatus.LaunchGate
}
