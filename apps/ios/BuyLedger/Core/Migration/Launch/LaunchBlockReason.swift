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

    /// 狀態檔讀不到，或不能確定哪一個資料庫是主要來源
    case stateFileUnavailable

    /// 空間不夠寫冷備份；選擇維持沒有訂單時，還包含照片需要的空間
    ///
    /// - Parameter requiredByteCount: 需要的位元組數
    case insufficientSpace(requiredByteCount: Int64)

    /// 共用資料庫是主要來源，但不能使用
    ///
    /// - Parameter cause: 不能使用的原因
    case sharedUnavailable(SharedUnavailableCause)

    /// 落地沒有完成
    ///
    /// - Parameters:
    ///   - failure: 沒有完成的原因
    ///   - attemptCount: 已經試過的次數，記不下來時為 `nil`
    case landingFailed(LandingFailure, attemptCount: Int?)

    /// SwiftData 是主要來源卻沒有訂單，共用資料庫有
    ///
    /// - Parameter canRestore: 共用資料庫的內容是否完整，可以用來還原
    case legacyStoreEmpty(canRestore: Bool)

    /// 還沒改以共用資料庫為主，以共用資料庫為主的版本不顯示 SwiftData 的帳本
    ///
    /// - Parameter reason: 沒有完成的原因
    case switchAborted(MigrationAttentionReason)
}

// MARK: - Computed Properties

extension LaunchBlockReason {

    /// SwiftData 正常開啟時可以選擇的動作；畫面使用 `LaunchBlock` 的 `resolutions`
    var resolutions: [LaunchResolution] {
        switch self {
        case .newerState:
            // 只能裝回較新的版本
            []

        case .insufficientSpace, .switchAborted:
            [.retry]

        case .stateFileUnavailable, .sharedUnavailable, .landingFailed(.photosMissing, _):
            [.retry, .continueWithLegacyStore]

        case .landingFailed(_, let attemptCount):
            // 次數記不下來時不會累加，只給重試就永遠沒有出口
            if let attemptCount, attemptCount < LaunchDecision.maximumLandingAttempts {
                [.retry]
            } else {
                [.retry, .continueWithLegacyStore]
            }

        case .legacyStoreEmpty(let canRestore):
            canRestore ? [.restoreFromSharedStore, .continueEmpty] : [.continueEmpty]
        }
    }
}
