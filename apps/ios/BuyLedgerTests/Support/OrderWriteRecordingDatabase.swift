//
//  OrderWriteRecordingDatabase.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/24.
//

import Foundation
import SwiftData
import Synchronization

@testable import BuyLedger

/// 記下每次寫入改動了哪些訂單的資料庫，也可以讓指定的一次寫入失敗
final class OrderWriteRecordingDatabase: Sendable {

    // MARK: - Properties

    /// 實際讀寫的資料庫
    private let database: BuyLedgerDatabase

    /// 第幾次寫入要失敗，從 1 開始；都不失敗時為 `nil`
    private let failingWrite: Int?

    /// 失敗的那一次寫入的原因
    private let failure: any Error

    /// 到目前為止的寫入
    private let log = Mutex(Log())

    // MARK: - Init

    /// 包裝一個資料庫
    ///
    /// - Parameters:
    ///   - database: 實際讀寫的資料庫
    ///   - failingWrite: 第幾次寫入要失敗，從 1 開始
    ///   - failure: 失敗的那一次寫入的原因
    init(
        _ database: BuyLedgerDatabase,
        failingWrite: Int? = nil,
        failure: any Error = CocoaError(.fileWriteUnknown)
    ) {
        self.database = database
        self.failingWrite = failingWrite
        self.failure = failure
    }
}

// MARK: - Nested Types

extension OrderWriteRecordingDatabase {

    /// 一次寫入改動的訂單編號，依編號排序
    struct Write: Equatable, Sendable {

        /// 新增的訂單
        let insertedOrderIDs: [String]

        /// 更新的訂單
        let updatedOrderIDs: [String]

        /// 刪除的訂單
        let deletedOrderIDs: [String]
    }

    /// 到目前為止的寫入
    private struct Log {

        /// 呼叫的次數，包含失敗的
        var callCount = 0

        /// 沒有失敗的寫入
        var writes: [Write] = []
    }
}

// MARK: - Computed Properties

extension OrderWriteRecordingDatabase {

    /// 呼叫寫入的次數，包含失敗的
    var writeCount: Int {
        log.withLock { $0.callCount }
    }

    /// 沒有失敗的寫入，依序排列
    var writes: [Write] {
        log.withLock { $0.writes }
    }
}

// MARK: - BuyLedgerDatabaseProtocol

extension OrderWriteRecordingDatabase: BuyLedgerDatabaseProtocol {

    /// 直接讀取
    ///
    /// - Parameter body: 讀取的內容
    /// - Returns: `body` 的回傳值
    /// - Throws: `body` 丟出的錯誤
    func read<Value: Sendable, Failure: Error>(
        _ body: @Sendable (ModelContext) throws(Failure) -> Value
    ) async throws(Failure) -> Value {
        try await database.read(body)
    }

    /// 執行寫入的內容後記下改動的訂單；輪到要失敗的一次時不存檔
    ///
    /// - Parameter body: 寫入的內容
    /// - Returns: `body` 的回傳值
    /// - Throws: `body` 丟出的錯誤、儲存失敗，或依設定丟出的儲存失敗
    func write<Value: Sendable, Failure: StorageFailureWrapping>(
        _ body: @Sendable (ModelContext) throws(Failure) -> Value
    ) async throws(Failure) -> Value {
        let callCount = log.withLock { log in
            log.callCount += 1
            return log.callCount
        }
        return try await database.write { context throws(Failure) in
            let value = try body(context)
            guard callCount != failingWrite else {
                throw Failure.storage(.saveFailed(underlying: failure))
            }
            let insertedModels = context.insertedModelsArray
            let insertedIDs = Set(insertedModels.map { $0.persistentModelID })
            // 新增的紀錄還沒存檔前也可能算進有改動的紀錄
            let updatedModels = context.changedModelsArray.filter { model in
                !insertedIDs.contains(model.persistentModelID)
            }
            let write = Write(
                insertedOrderIDs: orderIDs(in: insertedModels),
                updatedOrderIDs: orderIDs(in: updatedModels),
                deletedOrderIDs: orderIDs(in: context.deletedModelsArray)
            )
            log.withLock { $0.writes.append(write) }
            return value
        }
    }

    /// 把資料庫移到隔離目錄
    ///
    /// - Returns: 隔離目錄，沒有移動時為 `nil`
    /// - Throws: 移動失敗時丟出 `PersistenceRecoveryError`
    func quarantineStore() async throws(PersistenceRecoveryError) -> URL? {
        try await database.quarantineStore()
    }
}

// MARK: - Private Method

private extension OrderWriteRecordingDatabase {

    /// 取出紀錄中的訂單編號
    ///
    /// - Parameter models: 各種紀錄
    /// - Returns: 排序後的訂單編號
    func orderIDs(in models: [any PersistentModel]) -> [String] {
        models.compactMap { ($0 as? OrderRecord)?.id }.sorted()
    }
}
