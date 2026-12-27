//
//  BLUITestMigration.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/24.
//

#if DEBUG

/// UI 測試的啟動要經過正式的準備流程時，裝置從哪一種狀況開始
enum BLUITestMigration: String, CaseIterable, Sendable {

    /// 種子寫進 SwiftData，主內容出現之前完成匯入，改以共用資料庫為主並記下 SwiftData 已經退役
    case switched

    /// 種子寫進 SwiftData，使用檔案資料庫並回報沒有可用空間，切換中止而顯示阻擋畫面
    case notSwitched

    /// 沒有 SwiftData、共用資料庫與遷移紀錄，和第一次安裝相同，不寫入種子
    case newInstallation
}

#endif
