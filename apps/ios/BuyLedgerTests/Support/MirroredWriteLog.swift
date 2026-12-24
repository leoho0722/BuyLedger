//
//  MirroredWriteLog.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/24.
//

import Synchronization

@testable import BuyLedger

/// 依順序收集在第二個資料庫重做的結果
final class MirroredWriteLog: Sendable {

    // MARK: - Properties

    /// 由鎖保護的紀錄
    private let storage = Mutex<[Entry]>([])
}

// MARK: - Nested Types

extension MirroredWriteLog {

    /// 一次重做的紀錄
    struct Entry: Equatable {

        /// 操作的名稱
        let operationName: String

        /// 重做的結果
        let outcome: MirroredWriteOutcome
    }
}

// MARK: - Computed Properties

extension MirroredWriteLog {

    /// 目前為止的紀錄
    var entries: [Entry] {
        storage.withLock { $0 }
    }
}

// MARK: - Internal Method

extension MirroredWriteLog {

    /// 加入一筆紀錄
    ///
    /// - Parameter entry: 要加入的紀錄
    func append(_ entry: Entry) {
        storage.withLock { $0.append(entry) }
    }
}
