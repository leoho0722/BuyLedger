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

    /// SwiftData 的訂單筆數，讀不到時為 `nil`
    var legacyOrderCount: Int?

    /// 共用資料庫的訂單筆數，讀不到或沒有開啟時為 `nil`
    var sharedOrderCount: Int?

    /// 使用者選的動作沒有做完，畫面要說明
    var hasFailedResolution = false

    /// SwiftData 的資料庫是否正常開啟
    var isLegacyStoreAvailable = true
}

// MARK: - Computed Properties

extension LaunchBlock {

    /// 使用者可以選擇的動作；SwiftData 也打不開時沒有資料可以繼續使用，改為先復原它
    ///
    /// - Note: 不知道哪一份是最新的時候只能重試：復原之後再繼續，會移開可能完好的共用資料庫
    var resolutions: [LaunchResolution] {
        guard !isLegacyStoreAvailable else {
            return reason.resolutions
        }
        guard reason != .stateFileUnavailable else {
            return [.retry]
        }
        return reason.resolutions.map {
            $0 == .continueWithLegacyStore ? .recoverLegacyStore : $0
        }
    }
}
