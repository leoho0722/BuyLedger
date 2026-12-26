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

    /// 使用檔案資料庫並回報沒有可用空間，切換中止而顯示阻擋畫面
    case notSwitched
}

#endif
