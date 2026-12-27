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

    /// 新安裝建立空的共用資料庫
    case createLedger

    /// 記下這台裝置沒有 SwiftData，並以共用資料庫為主
    case recordNewInstallation

    /// 開啟等著匯入的 SwiftData
    case openLegacyStore

    /// 把狀態檔記錄的改回以 SwiftData 為主的時間補寫進共用資料庫
    case repairLandingRecord

    /// 檢查共用資料庫的檔案是否毀損
    case checkLedger

    /// 計算 SwiftData 的訂單
    case countLegacyOrders

    /// 這次不檢查共用資料庫；SwiftData 沒有訂單時記下來，之後重建要移開它，不可以就地清空
    case protectLedger

    /// 確認兩邊相同之後，改以共用資料庫為主
    case switchPrimary

    /// 在狀態檔記下 SwiftData 已經退役，以及它的資料截至什麼時候
    case retireLegacyStore

    /// 把狀態檔的切換時間與退役補寫進共用資料庫，之後刪除之前的版本寫回的序號
    case repairSwitchRecord
}

// MARK: - Computed Properties

extension LaunchStep {

    /// 要顯示準備中的畫面；這些步驟另外計算中斷的次數，不算在開啟共用資料庫的次數內
    var isLengthy: Bool {
        self == .switchPrimary
    }

    /// 是否會讀寫共用資料庫；不會時中斷了也不算在開啟共用資料庫的次數內
    var usesLedger: Bool {
        self != .openLegacyStore
    }
}
