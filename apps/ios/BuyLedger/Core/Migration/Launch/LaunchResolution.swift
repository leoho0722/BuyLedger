//
//  LaunchResolution.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/24.
//

/// 使用者在阻擋畫面可以選擇的動作；`rawValue` 是交給共用模組的處置代碼
enum LaunchResolution: String, CaseIterable, Sendable {

    /// 再試一次
    case retry

    /// 狀態檔讀不到，把它改名保留，依這台裝置上的資料重新判斷
    case continueWithLocalData

    /// 把共用資料庫移開保留，再重新判斷
    case moveSharedLedgerAside

    /// SwiftData 打不開或匯入不了，把它的檔案移到備份目錄；重新啟動後，共用資料庫有訂單時再由使用者選擇
    case recoverLegacyStore

    /// SwiftData 沒有訂單，使用共用資料庫的資料；字串沿用之前的代碼
    case restoreFromSharedLedger = "restoreFromSharedStore"

    /// SwiftData 已經退役，以空白帳本開始
    case startEmpty

    /// 再匯入一次已經退役的 SwiftData
    case importRetiredStore
}

// MARK: - Computed Properties

extension LaunchResolution {

    /// 是否會改變主要來源，或讓目前的資料看不到；啟用 App 鎖定時，要先解鎖才能執行
    var needsUnlock: Bool {
        switch self {
        case .retry:
            false

        case .continueWithLocalData, .moveSharedLedgerAside, .recoverLegacyStore,
             .restoreFromSharedLedger, .startEmpty, .importRetiredStore:
            true
        }
    }

    /// 執行之後可能看不到部分資料，要先再確認一次
    var needsConfirmation: Bool {
        switch self {
        case .retry, .restoreFromSharedLedger:
            false

        case .continueWithLocalData, .moveSharedLedgerAside, .recoverLegacyStore, .startEmpty,
             .importRetiredStore:
            true
        }
    }

    /// 執行時放行一次的事；只有重試會再開啟之前讓 App 終止的共用資料庫，其他動作不開啟就移開它
    var allowances: LaunchAllowances {
        let canTouchSuspendedLedger = switch self {
        case .retry:
            true

        case .continueWithLocalData, .moveSharedLedgerAside, .recoverLegacyStore,
             .restoreFromSharedLedger, .startEmpty, .importRetiredStore:
            false
        }
        return LaunchAllowances(
            canTouchSuspendedLedger: canTouchSuspendedLedger,
            canImportPastLimit: true,
            canMoveAsidePastLimit: true,
            canRebuildUnchangedSource: true
        )
    }
}
