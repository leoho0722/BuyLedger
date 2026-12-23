//
//  LegacyDatabaseSpy.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/24.
//

import Foundation
import SwiftData
import Synchronization

@testable import BuyLedger

/// 計算讀寫次數的資料庫，也可以在第一次讀取之後插入動作，或讓之後的讀取失敗
final class LegacyDatabaseSpy: BuyLedgerDatabaseProtocol {

    // MARK: - Properties

    /// 實際讀寫的資料庫
    private let database: BuyLedgerDatabase

    /// 第一次讀取之後執行的動作
    private let afterFirstRead: @Sendable () async -> Void

    /// 第一次之後的讀取是否都失敗
    private let failsAfterFirstRead: Bool

    /// 讀取與寫入的次數
    private let counts = Mutex(Counts())

    // MARK: - Init

    /// 包裝一個資料庫
    ///
    /// - Parameters:
    ///   - database: 實際讀寫的資料庫
    ///   - failsAfterFirstRead: 第一次之後的讀取是否都失敗
    ///   - afterFirstRead: 第一次讀取之後執行的動作
    init(
        _ database: BuyLedgerDatabase,
        failsAfterFirstRead: Bool = false,
        afterFirstRead: @escaping @Sendable () async -> Void = {}
    ) {
        self.database = database
        self.failsAfterFirstRead = failsAfterFirstRead
        self.afterFirstRead = afterFirstRead
    }
}

// MARK: - Nested Types

extension LegacyDatabaseSpy {

    /// 讀取與寫入的次數
    private struct Counts {

        /// 讀取的次數
        var reads = 0

        /// 寫入的次數
        var writes = 0
    }
}

// MARK: - Computed Properties

extension LegacyDatabaseSpy {

    /// 讀取的次數
    var readCount: Int {
        counts.withLock { $0.reads }
    }

    /// 寫入的次數
    var writeCount: Int {
        counts.withLock { $0.writes }
    }
}

// MARK: - BuyLedgerDatabaseProtocol

extension LegacyDatabaseSpy {

    func read<Value: Sendable, Failure: Error>(
        _ body: @Sendable (ModelContext) throws(Failure) -> Value
    ) async throws(Failure) -> Value {
        let readCount = counts.withLock { counts in
            counts.reads += 1
            return counts.reads
        }
        let failure = PersistenceError.fetchFailed(underlying: CocoaError(.fileReadUnknown))
        if failsAfterFirstRead, readCount > 1, let failure = failure as? Failure {
            throw failure
        }

        let value = try await database.read(body)
        if readCount == 1 {
            await afterFirstRead()
        }
        return value
    }

    func write<Value: Sendable, Failure: StorageFailureWrapping>(
        _ body: @Sendable (ModelContext) throws(Failure) -> Value
    ) async throws(Failure) -> Value {
        counts.withLock { $0.writes += 1 }
        return try await database.write(body)
    }

    func quarantineStore() async throws(PersistenceRecoveryError) -> URL? {
        counts.withLock { $0.writes += 1 }
        return try await database.quarantineStore()
    }
}
