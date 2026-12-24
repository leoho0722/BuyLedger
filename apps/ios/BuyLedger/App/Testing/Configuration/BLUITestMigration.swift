//
//  BLUITestMigration.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/24.
//

#if DEBUG

/// UI 測試啟動時資料遷移要做到哪裡
enum BLUITestMigration: String, CaseIterable, Sendable {

    /// 主內容出現之前完成匯入，並改以共用資料庫為主
    case switched

    /// 主內容出現之前完成匯入，仍以 SwiftData 為主
    case notSwitched

    /// 啟動時不匯入
    case disabled
}

#endif
