//
//  LaunchBlockReason.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/24.
//

/// 啟動時不能顯示主內容的原因
enum LaunchBlockReason: Codable, Hashable, Sendable {

    /// 狀態檔由較新版本的 App 寫入
    case newerState

    /// 狀態檔存在但讀不到，不能確定哪一個資料庫是主要來源
    ///
    /// - Parameter canRebuildFromLedger: 共用資料庫的紀錄是否能確定主要來源或退役，可以用它重建狀態檔
    case stateFileUnreadable(canRebuildFromLedger: Bool)

    /// 判斷的結果寫不進狀態檔或共用資料庫
    case stateFileUnwritable

    /// 空間不夠寫冷備份；選擇的動作要匯入 SwiftData 時，還包含照片需要的空間
    ///
    /// - Parameter requiredByteCount: 需要的位元組數
    case insufficientSpace(requiredByteCount: Int64)

    /// 要使用共用資料庫，但它不能使用
    ///
    /// - Parameter cause: 不能使用的原因
    case sharedUnavailable(SharedUnavailableCause)

    /// 已經以共用資料庫為主，但 SwiftData 退役的紀錄寫不進狀態檔
    case retirementNotRecorded

    /// 移開共用資料庫的動作沒有做完
    case moveAsideUnfinished

    /// 還沒匯入，而且連續幾次在開啟共用資料庫時中斷，這次沒有開啟
    ///
    /// - Parameter canMoveAside: SwiftData 沒有訂單或讀不到筆數；重試會再開啟一次，所以另外提供移開
    case openingInterrupted(canMoveAside: Bool)

    /// 沒有可以匯入的訂單，共用資料庫卻有
    ///
    /// - Parameter canRestore: 共用資料庫的內容是否完整，可以用來還原
    case legacyStoreEmpty(canRestore: Bool)

    /// SwiftData 已經退役，共用資料庫又不是主要來源，由使用者決定怎麼開始
    case legacyStoreRetired

    /// 還沒改以共用資料庫為主，不顯示 SwiftData 的帳本
    ///
    /// - Parameter reason: 沒有完成的原因
    case switchNotCompleted(MigrationAttentionReason)
}

// MARK: - Computed Properties

extension LaunchBlockReason {

    /// 這個原因可以選擇的動作；畫面使用 `LaunchBlock` 的 `resolutions`
    var resolutions: [LaunchResolution] {
        switch self {
        case .newerState:
            // 只能裝回較新的版本
            []

        case .stateFileUnwritable, .insufficientSpace, .retirementNotRecorded,
             .moveAsideUnfinished, .sharedUnavailable(.notCreated):
            // 排除寫不進去的原因之後，重試會從停下的地方接著做
            [.retry]

        case .stateFileUnreadable:
            [.retry, .continueWithLocalData]

        case .sharedUnavailable:
            [.retry, .moveSharedLedgerAside]

        case .openingInterrupted(let canMoveAside):
            canMoveAside ? [.retry, .moveSharedLedgerAside] : [.retry]

        case .legacyStoreEmpty(let canRestore):
            canRestore
                ? [.restoreFromSharedLedger, .moveSharedLedgerAside]
                : [.moveSharedLedgerAside]

        case .legacyStoreRetired:
            [.startEmpty, .importRetiredStore]

        case .switchNotCompleted(let reason):
            reason.launchResolutions
        }
    }

    /// 是否可以打開資料遷移狀態頁；只有遷移還沒完成時，狀態頁有阻擋畫面沒寫的內容
    var offersMigrationStatus: Bool {
        switch self {
        case .openingInterrupted, .moveAsideUnfinished, .switchNotCompleted:
            true

        case .newerState, .stateFileUnreadable, .stateFileUnwritable, .insufficientSpace,
             .sharedUnavailable, .retirementNotRecorded, .legacyStoreEmpty, .legacyStoreRetired:
            false
        }
    }

    /// 狀態頁顯示的原因，和阻擋畫面說的是同一件事
    var attentionReason: MigrationAttentionReason {
        switch self {
        case .newerState:
            .newerStateFile

        case .stateFileUnreadable, .stateFileUnwritable, .retirementNotRecorded:
            .stateFileUnavailable

        case .insufficientSpace:
            .insufficientSpace

        case .sharedUnavailable, .legacyStoreRetired:
            .sharedLedgerUnreadable

        case .moveAsideUnfinished:
            .moveAsideUnfinished

        case .openingInterrupted:
            .repeatedInterruptions

        case .legacyStoreEmpty:
            .legacyStoreEmpty

        case .switchNotCompleted(let reason):
            reason
        }
    }
}

private extension MigrationAttentionReason {

    /// 切換沒有完成時可以選擇的動作
    var launchResolutions: [LaunchResolution] {
        switch self {
        case .legacyStoreUnavailable, .backupFailed:
            // 讀不出 SwiftData 或寫不出備份時不會匯入；一直排除不了時，只剩保留它並從空白開始
            [.retry, .recoverLegacyStore]

        case .sharedLedgerIsPrimary, .sharedLedgerUnreadable:
            // 不可以清空或寫不進去的那一份要先移開，才能建立新的
            [.retry, .moveSharedLedgerAside]

        case .newerStateFile, .stateFileUnavailable, .moveAsideUnfinished,
             .tooManyMovedAsideCopies, .legacyStoreEmpty, .insufficientSpace, .repeatedFailures,
             .repeatedInterruptions, .switchAborted:
            [.retry]
        }
    }
}
