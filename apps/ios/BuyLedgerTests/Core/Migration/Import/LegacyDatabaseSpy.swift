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

/// 計算讀寫次數的資料庫，也可以在第一次讀取或每次寫入之後插入動作，或讓之後的讀取失敗
final class LegacyDatabaseSpy: Sendable {

    // MARK: - Properties

    /// 實際讀寫的資料庫
    private let database: BuyLedgerDatabase

    /// 第一次讀取之後執行的動作
    private let afterFirstRead: @Sendable () async -> Void

    /// 每次寫入之後執行的動作
    private let afterWrite: @Sendable () async -> Void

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
    ///   - afterWrite: 每次寫入之後執行的動作
    init(
        _ database: BuyLedgerDatabase,
        failsAfterFirstRead: Bool = false,
        afterFirstRead: @escaping @Sendable () async -> Void = {},
        afterWrite: @escaping @Sendable () async -> Void = {}
    ) {
        self.database = database
        self.failsAfterFirstRead = failsAfterFirstRead
        self.afterFirstRead = afterFirstRead
        self.afterWrite = afterWrite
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

extension LegacyDatabaseSpy: BuyLedgerDatabaseProtocol {

    /// 計次後讀取；依設定讓第一次之後的讀取失敗，或在第一次讀取之後執行動作
    ///
    /// - Parameter body: 讀取的內容
    /// - Returns: `body` 的回傳值
    /// - Throws: `body` 丟出的錯誤，或依設定丟出的讀取失敗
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

    /// 計次後寫入，再執行寫入之後的動作
    ///
    /// - Parameter body: 寫入的內容
    /// - Returns: `body` 的回傳值
    /// - Throws: `body` 丟出的錯誤或儲存失敗
    func write<Value: Sendable, Failure: StorageFailureWrapping>(
        _ body: @Sendable (ModelContext) throws(Failure) -> Value
    ) async throws(Failure) -> Value {
        counts.withLock { $0.writes += 1 }
        let value = try await database.write(body)
        await afterWrite()
        return value
    }

    /// 計次後把資料庫移到隔離目錄
    ///
    /// - Returns: 隔離目錄，沒有移動時為 `nil`
    /// - Throws: 移動失敗時丟出 `PersistenceRecoveryError`
    func quarantineStore() async throws(PersistenceRecoveryError) -> URL? {
        counts.withLock { $0.writes += 1 }
        return try await database.quarantineStore()
    }
}
