//
//  BLUITestMigration.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/24.
//

#if DEBUG

/// 種子寫進 SwiftData 時，UI 測試的啟動要把資料遷移做到哪裡
enum BLUITestMigration: String, CaseIterable, Sendable {

    /// 主內容出現之前完成匯入，改以共用資料庫為主並記下 SwiftData 已經退役
    case switched

    /// 使用檔案資料庫並回報沒有可用空間，切換中止而顯示阻擋畫面
    case notSwitched
}

#endif
