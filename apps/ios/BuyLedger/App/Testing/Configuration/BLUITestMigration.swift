//
//  BLUITestMigration.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/24.
//

#if DEBUG

/// UI 測試啟動時資料遷移要做到哪裡
enum BLUITestMigration: String, CaseIterable, Sendable {

    /// 啟動時不匯入
    case disabled

    /// 主內容出現之前完成匯入
    case completed
}

#endif
