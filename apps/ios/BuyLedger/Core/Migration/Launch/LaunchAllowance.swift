//
//  LaunchAllowance.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

/// 使用者選了處置之後放行一次的事；自動的啟動沒有任何一項
enum LaunchAllowance: CaseIterable, Hashable, Sendable {

    /// 開啟或移開之前連續讓 App 終止的共用資料庫
    case touchSuspendedLedger

    /// 匯入連續失敗或中斷太多次之後再匯入
    case importPastLimit

    /// 移開保留的份數到了上限之後再移開
    case moveAsidePastLimit

    /// 來源和上次切換中止時相同，仍重建一次
    case rebuildUnchangedSource
}
