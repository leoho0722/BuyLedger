//
//  MigrationRequest.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/23.
//

/// 可以交給遷移引擎執行的工作
enum MigrationRequest: Hashable, Sendable {

    /// 啟動時讀取遷移狀態，需要時匯入 SwiftData 並改以共用資料庫為主，或移開不能使用的共用資料庫
    case prepareLedger

    /// 使用者在阻擋畫面選了一個動作
    ///
    /// - Parameters:
    ///   - resolution: 選擇的動作
    ///   - reason: 做選擇時畫面顯示的原因，和目前的不同時不執行
    case resolveBlock(LaunchResolution, reason: LaunchBlockReason)

    /// 主內容出現之後整理啟動留下的檔案：寫到一半與過期的冷備份，以及沒有訂單使用的照片
    case cleanUpAfterLaunch

    /// 重新讀出狀態頁顯示的筆數與遷移紀錄
    case refreshReport
}

// MARK: - Nested Types

extension MigrationRequest {

    /// 引擎接受一種工作的條件
    enum Acceptance: Equatable, Sendable {

        /// 只在還沒決定能不能顯示主內容時；之後已經有畫面在使用資料庫
        case whileChecking

        /// 只在阻擋畫面還顯示同一個原因時
        ///
        /// - Parameter reason: 使用者看到的原因
        case whileBlocked(LaunchBlockReason)

        /// 每次啟動只執行一次
        case oncePerLaunch

        /// 只讀出筆數與紀錄，不改變任何一邊的帳本；阻擋畫面顯示時也接受
        ///
        /// - Note: 還沒切換而共用資料庫還沒開啟時 (包含阻擋畫面) 會開啟它，並計入一次還沒做完的啟動
        case readOnly
    }
}

// MARK: - Computed Properties

extension MigrationRequest {

    /// 引擎接受這件工作的條件
    var acceptance: Acceptance {
        switch self {
        case .prepareLedger:
            .whileChecking

        case .resolveBlock(_, let reason):
            .whileBlocked(reason)

        case .cleanUpAfterLaunch:
            // 每個視窗都會送出，一次啟動整理一次就夠
            .oncePerLaunch

        case .refreshReport:
            .readOnly
        }
    }

    /// 記在 log 的名稱，不含使用者選擇的內容
    var logName: String {
        String(String(describing: self).prefix { $0 != "(" })
    }
}
