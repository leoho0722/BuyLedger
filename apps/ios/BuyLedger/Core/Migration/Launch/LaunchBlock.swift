//
//  LaunchBlock.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/24.
//

/// 阻擋畫面顯示的內容
struct LaunchBlock: Codable, Hashable, Sendable {

    // MARK: - Properties

    /// 不能顯示主內容的原因
    let reason: LaunchBlockReason

    /// SwiftData 資料庫的狀況
    var legacyStore = LegacyStoreSummary.missing

    /// 共用資料庫的訂單筆數，讀不到或沒有開啟時為 `nil`
    var sharedOrderCount: Int?

    /// 使用者選的動作沒有做完，畫面要說明
    var hasFailedResolution = false
}

// MARK: - Computed Properties

extension LaunchBlock {

    /// 使用者可以選擇的動作；裝置上沒有 SwiftData 時不列出要用到它的動作
    var resolutions: [LaunchResolution] {
        switch (reason, legacyStore) {
        case (.legacyStoreRetired, .missing), (.legacyStoreRetired, .retired(_, isStored: false)):
            reason.resolutions.filter { $0 != .importRetiredStore }

        case (_, _):
            reason.resolutions
        }
    }
}
