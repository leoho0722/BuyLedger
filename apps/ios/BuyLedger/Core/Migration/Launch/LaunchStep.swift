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

    /// 不開啟共用資料庫就把它移開並建立空的；開啟它連續讓 App 終止時使用
    case moveAsideWithoutOpening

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

    /// 確認兩邊相同之後，改以共用資料庫為主
    case switchPrimary

    /// 把狀態檔的切換時間補寫進共用資料庫，並清除沒有完成的落地
    case repairSwitchRecord
}

// MARK: - Computed Properties

extension LaunchStep {

    /// 要顯示準備中的畫面；這些步驟另外計算中斷的次數，不算在開啟共用資料庫的次數內
    var isLengthy: Bool {
        self == .land || self == .switchPrimary
    }
}
