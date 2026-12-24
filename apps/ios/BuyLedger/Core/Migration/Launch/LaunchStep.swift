//
//  LaunchStep.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/24.
//

/// 啟動判斷要求先做的一步；做完要重新判斷，每一步在同一次判斷只做一次
enum LaunchStep: CaseIterable, Hashable, Sendable {

    /// 開啟共用資料庫並讀出遷移狀態
    case openLedger

    /// 依共用資料庫的紀錄推斷主要來源，寫出新的狀態檔
    case establishState

    /// 把共用資料庫移開並建立空的；之前沒做完時接著做
    case moveAside

    /// 把狀態檔的落地時間補寫進共用資料庫
    case repairLandingRecord

    /// 檢查共用資料庫的檔案是否毀損
    case checkLedger

    /// 計算 SwiftData 的訂單
    case countLegacyOrders

    /// 這次不檢查共用資料庫；SwiftData 沒有訂單時記下來，之後重建要移開它，不可以就地清空
    case protectLedger

    /// 把共用資料庫的資料寫回 SwiftData
    case land
}
