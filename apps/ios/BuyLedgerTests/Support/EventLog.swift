//
//  EventLog.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/24.
//

import Synchronization

/// 依發生的順序記下事件，讓測試檢查並行的工作實際的先後
final class EventLog: Sendable {

    // MARK: - Properties

    /// 由鎖保護的事件
    private let storage = Mutex<[String]>([])
}

// MARK: - Computed Properties

extension EventLog {

    /// 目前為止的事件
    var events: [String] {
        storage.withLock { $0 }
    }
}

// MARK: - Internal Method

extension EventLog {

    /// 記下一個事件
    ///
    /// - Parameter event: 事件的名稱
    func append(_ event: String) {
        storage.withLock { $0.append(event) }
    }
}
