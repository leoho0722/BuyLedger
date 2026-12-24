//
//  MigrationRequest.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/23.
//

/// 可以交給遷移引擎執行的工作
enum MigrationRequest: String, CaseIterable, Sendable {

    /// 啟動時讀取遷移狀態，並做完或開始移開不能使用的共用資料庫；兩邊可能不同時接著比對
    case prepareLedger

    /// 前提成立時把 SwiftData 的資料匯入共用資料庫
    case importLegacyStore

    /// 今天還沒比對過，或兩邊可能不同時比對
    case compareStoresDaily

    /// 立刻比對：重做的寫入結果不同或不明，或使用者要求
    case compareStores

    /// 使用者要求重新檢查：不管之前失敗或中斷過幾次，再匯入或比對一次
    case recheck

    /// 重新讀出狀態頁顯示的筆數與遷移紀錄
    case refreshReport
}

// MARK: - Nested Types

extension MigrationRequest {

    /// 引擎接受一種工作的條件
    enum Acceptance: Equatable, Sendable {

        /// 只在主內容出現之前；之後已經有畫面在使用資料庫
        case beforeInterface

        /// 每次啟動只執行一次
        case oncePerLaunch

        /// 不限制
        case always
    }
}

// MARK: - Computed Properties

extension MigrationRequest {

    /// 引擎接受這件工作的條件
    var acceptance: Acceptance {
        switch self {
        case .prepareLedger:
            .beforeInterface

        case .importLegacyStore:
            // 每個視窗都會送出，重複執行會很快用完自動重試的次數
            .oncePerLaunch

        case .compareStoresDaily, .compareStores, .recheck, .refreshReport:
            .always
        }
    }
}
