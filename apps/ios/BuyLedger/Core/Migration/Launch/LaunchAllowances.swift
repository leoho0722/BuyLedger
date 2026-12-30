//
//  LaunchAllowances.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

/// 使用者選了處置之後放行一次的事；自動的啟動沒有任何一項
struct LaunchAllowances: Equatable, Sendable {

    // MARK: - Properties

    /// 每一項都放行
    static let all = LaunchAllowances(
        canTouchSuspendedLedger: true,
        canImportPastLimit: true,
        canMoveAsidePastLimit: true,
        canRebuildUnchangedSource: true
    )

    /// 開啟或移開之前連續讓 App 終止的共用資料庫
    var canTouchSuspendedLedger = false

    /// 匯入連續失敗或中斷太多次之後再匯入
    var canImportPastLimit = false

    /// 移開保留的份數到了上限之後再移開
    var canMoveAsidePastLimit = false

    /// 來源和上次切換中止時相同，仍重建一次
    var canRebuildUnchangedSource = false
}
