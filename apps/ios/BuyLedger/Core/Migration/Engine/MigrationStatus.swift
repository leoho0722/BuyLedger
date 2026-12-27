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
    var gate = LaunchGate.checking

    /// 目前的階段
    var mode = MigrationMode.notImported

    /// SwiftData 的資料有沒有匯入，主內容可以出現之後才有意義
    var legacyData = LegacyDataState.pendingImport

    /// 狀態頁顯示的筆數與遷移紀錄；沒有要求過，或這次啟動還沒有做完匯入時為 `nil`
    var report: MigrationReport?
}

// MARK: - Nested Types

extension MigrationStatus {

    /// 主內容出現之前的關卡
    enum LaunchGate: Equatable, Sendable {

        /// 正在判斷能不能顯示主內容，通常很快，不顯示任何內容
        case checking

        /// 正在改以共用資料庫為主，或執行使用者選的動作
        case preparing

        /// 不能顯示主內容，由使用者決定
        ///
        /// - Parameter block: 阻擋畫面的內容
        case blocked(LaunchBlock)

        /// SwiftData 是主要來源卻打不開，要先復原它的檔案再重新啟動
        case legacyStoreUnavailable

        /// 可以顯示主內容
        case ready
    }
}
