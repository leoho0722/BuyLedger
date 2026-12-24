//
//  LaunchResolution.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/24.
//

/// 使用者在阻擋畫面可以選擇的動作
enum LaunchResolution: CaseIterable, Hashable, Sendable {

    /// 再試一次
    case retry

    /// 移開共用資料庫，以 SwiftData 現有的資料繼續
    case continueWithLegacyStore

    /// SwiftData 也打不開，把它的檔案移到備份目錄，重新啟動後使用空白的資料庫
    case recoverLegacyStore

    /// 以共用資料庫的資料填回沒有訂單的 SwiftData
    case restoreFromSharedStore

    /// 維持 SwiftData 沒有訂單，清空共用資料庫後重新匯入
    case continueEmpty
}

// MARK: - Computed Properties

extension LaunchResolution {

    /// 是否會改變主要來源或清空資料；啟用 App 鎖定時，要先解鎖才能執行
    var needsUnlock: Bool {
        switch self {
        case .retry, .recoverLegacyStore:
            false

        case .continueWithLegacyStore, .restoreFromSharedStore, .continueEmpty:
            true
        }
    }

    /// 執行之後可能看不到部分資料，要先再確認一次；復原 SwiftData 由它自己的畫面確認
    var needsConfirmation: Bool {
        switch self {
        case .retry, .recoverLegacyStore, .restoreFromSharedStore:
            false

        case .continueWithLegacyStore, .continueEmpty:
            true
        }
    }
}
