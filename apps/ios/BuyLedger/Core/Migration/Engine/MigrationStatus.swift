//
//  MigrationStatus.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/24.
//

/// 遷移目前的狀態，根畫面與狀態頁都由它決定顯示的內容
struct MigrationStatus: Equatable, Sendable {

    // MARK: - Properties

    /// 主內容能不能出現
    var gate = LaunchGate.preparing

    /// 目前的階段
    var mode = MigrationMode.notImported

    /// 狀態頁顯示的筆數與遷移紀錄；沒有要求過，或這次啟動還沒有做完匯入或比對時為 `nil`
    var report: MigrationReport?
}

// MARK: - Nested Types

extension MigrationStatus {

    /// 主內容出現之前的關卡
    enum LaunchGate: Equatable, Sendable {

        /// 正在準備，還不能顯示主內容
        case preparing

        /// 可以顯示主內容
        case ready
    }
}
