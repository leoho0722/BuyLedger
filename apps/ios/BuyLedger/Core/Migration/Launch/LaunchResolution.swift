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
}

// MARK: - Computed Properties

extension LaunchResolution {

    /// 是否會改變主要來源或清空資料；啟用 App 鎖定時，要先解鎖才能執行
    var changesPrimaryStore: Bool {
        switch self {
        case .retry:
            false

        case .continueWithLegacyStore:
            true
        }
    }
}
