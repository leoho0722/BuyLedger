//
//  LaunchBlock.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/24.
//

/// 阻擋畫面顯示的內容
struct LaunchBlock: Hashable, Sendable {

    /// 不能顯示主內容的原因
    let reason: LaunchBlockReason

    /// SwiftData 的訂單筆數，讀不到時為 `nil`
    var legacyOrderCount: Int?

    /// 共用資料庫的訂單筆數，讀不到或沒有開啟時為 `nil`
    var sharedOrderCount: Int?

    /// 使用者選的動作沒有做完，畫面要說明
    var hasFailedResolution = false
}
