//
//  RecordingStoreFaultReporter.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedPresentation
import KotlinRuntime
import Synchronization

@testable import BuyLedger

/// 只記下收到哪些錯誤的回報物件，不中止測試
final class RecordingStoreFaultReporter: KotlinBase, SharedPresentation.StoreFaultReporter {

    // MARK: - Properties

    /// 由鎖保護的錯誤種類名稱
    private let storage = Mutex<[String]>([])

    // MARK: - Internal Method

    /// 記下錯誤的種類
    ///
    /// - Parameters:
    ///   - kind: 錯誤的種類
    ///   - detail: 不使用
    func report(kind: SharedPresentation.StoreFaultKind, detail: String) {
        let name = "\(kind)"
        storage.withLock { $0.append(name) }
    }
}

// MARK: - Computed Properties

extension RecordingStoreFaultReporter {

    /// 依收到順序的錯誤種類名稱
    var kindNames: [String] {
        storage.withLock { $0 }
    }
}
