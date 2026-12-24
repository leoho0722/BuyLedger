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

/// 計算讀寫次數的資料庫，也可以在指定的一次讀取或每次寫入之後插入動作，或從指定的一次開始讀取都失敗
final class LegacyDatabaseSpy: Sendable {

    // MARK: - Properties

    /// 實際讀寫的資料庫
    private let database: BuyLedgerDatabase

    /// 從第幾次讀取開始都失敗，從 1 開始；都不失敗時為 `nil`
    private let failingFromRead: Int?

    /// 在第幾次讀取之後執行動作，從 1 開始
    private let observedRead: Int

    /// 指定的一次讀取之後執行的動作
    private let afterRead: @Sendable () async -> Void

    /// 每次寫入之後執行的動作
    private let afterWrite: @Sendable () async -> Void

    /// 讀取與寫入的次數
    private let counts = Mutex(Counts())

    // MARK: - Init

    /// 包裝一個資料庫
    ///
    /// - Parameters:
    ///   - database: 實際讀寫的資料庫
    ///   - failingFromRead: 從第幾次讀取開始都失敗，從 1 開始
    ///   - observedRead: 在第幾次讀取之後執行動作，從 1 開始
    ///   - afterRead: 指定的一次讀取之後執行的動作
    ///   - afterWrite: 每次寫入之後執行的動作
    init(
        _ database: BuyLedgerDatabase,
        failingFromRead: Int? = nil,
        observedRead: Int = 1,
        afterRead: @escaping @Sendable () async -> Void = {},
        afterWrite: @escaping @Sendable () async -> Void = {}
    ) {
        self.database = database
        self.failingFromRead = failingFromRead
        self.observedRead = observedRead
        self.afterRead = afterRead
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

    /// 計次後讀取；依設定讓讀取失敗，或在讀取之後執行動作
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
        if let failingFromRead, readCount >= failingFromRead, let failure = failure as? Failure {
            throw failure
        }

        let value = try await database.read(body)
        if readCount == observedRead {
            await afterRead()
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
