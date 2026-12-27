//
//  BLUITestCredentialRequestCounter.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/27.
//

#if DEBUG

import Synchronization

/// 計算後端替身收到幾次憑證請求，由 AI 摘要的替身顯示在畫面上
final class BLUITestCredentialRequestCounter: Sendable {

    // MARK: - Properties

    /// 目前的次數
    private let storage = Mutex(0)
}

// MARK: - Computed Properties

extension BLUITestCredentialRequestCounter {

    /// 目前收到幾次憑證請求
    var count: Int {
        storage.withLock { $0 }
    }
}

// MARK: - Internal Method

extension BLUITestCredentialRequestCounter {

    /// 記下一次憑證請求
    func increment() {
        storage.withLock { $0 += 1 }
    }
}

#endif
