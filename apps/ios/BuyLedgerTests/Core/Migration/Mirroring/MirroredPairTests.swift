//
//  MirroredPairTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/24.
//

import BuyLedgerShared
import Foundation
import Synchronization
import Testing

@testable import BuyLedger

/// `MirroredPair` 的單元測試
struct MirroredPairTests {

    // spectra-scenario: shadow-dual-write / Saving an order during the shadow period
    /// 驗證兩邊執行同一個操作，呼叫端收到主要來源的內容，結果相同時照樣記錄一次
    ///
    /// - Throws: 建立或刪除暫存目錄失敗時丟出錯誤
    @Test
    func write_兩邊相同_回傳主要來源的內容並記錄相同() async throws {
        try await withPair(primary: { "\($0)!" }, secondary: { "\($0)!" }) { pair, records in
            // When
            let value = try await pair.write("save", describing: describe) { service throws(Failure) in
                try await service.save("A1")
            }
            await pair.mirroring.coordinator.waitUntilIdle()

            // Then
            #expect(value == "A1!")
            #expect(records.all == [Record(operationName: "save", outcome: .same)])
        }
    }

    /// 驗證回傳內容不同時記下欄位的名稱，呼叫端仍收到主要來源的內容
    ///
    /// - Throws: 建立或刪除暫存目錄失敗時丟出錯誤
    @Test
    func write_回傳內容不同_記錄欄位的名稱() async throws {
        try await withPair(primary: { "\($0)!" }, secondary: { "\($0)?" }) { pair, records in
            // When
            let value = try await pair.write("save", describing: describe) { service throws(Failure) in
                try await service.save("A1")
            }
            await pair.mirroring.coordinator.waitUntilIdle()

            // Then
            let difference = ReturnedContentDifference(
                primaryCode: "succeeded",
                secondaryCode: "succeeded",
                fieldNames: ["name"]
            )
            #expect(value == "A1!")
            #expect(records.all == [Record(operationName: "save", outcome: .different(difference))])
            #expect(pair.mirroring.coordinator.suspicion == .difference)
        }
    }

    // spectra-scenario: shadow-dual-write / The shared repository fails
    /// 驗證第二個資料庫失敗時呼叫端不受影響，並記下失敗的代碼
    ///
    /// - Throws: 建立或刪除暫存目錄失敗時丟出錯誤
    @Test
    func write_第二個資料庫失敗_記錄失敗的代碼() async throws {
        let secondary: Service.Save = { _ throws(Failure) in
            throw Failure(resultCode: "saveFailed", isOutcomeUnknown: false)
        }
        try await withPair(primary: { $0 }, secondary: secondary) { pair, records in
            // When
            try await pair.write("remove") { service throws(Failure) in
                _ = try await service.save("A1")
            }
            await pair.mirroring.coordinator.waitUntilIdle()

            // Then
            let difference = ReturnedContentDifference(
                primaryCode: "succeeded",
                secondaryCode: "saveFailed",
                fieldNames: []
            )
            #expect(
                records.all == [Record(operationName: "remove", outcome: .different(difference))]
            )
        }
    }

    /// 驗證不能確定第二個資料庫有沒有寫入時記成不明，並留下缺口
    ///
    /// - Throws: 建立或刪除暫存目錄失敗時丟出錯誤
    @Test
    func write_第二個資料庫的結果不明_記成不明並留下缺口() async throws {
        let secondary: Service.Save = { _ throws(Failure) in
            throw Failure(resultCode: "interrupted", isOutcomeUnknown: true)
        }
        try await withPair(primary: { $0 }, secondary: secondary) { pair, records in
            // When
            try await pair.write("remove") { service throws(Failure) in
                _ = try await service.save("A1")
            }
            await pair.mirroring.coordinator.waitUntilIdle()

            // Then
            #expect(records.all == [Record(operationName: "remove", outcome: .unknown)])
            #expect(pair.mirroring.coordinator.suspicion == .lostWrites)
        }
    }

    // spectra-scenario: shadow-dual-write / The SwiftData write fails
    /// 驗證主要來源失敗時丟出原本的錯誤，不在第二個資料庫執行也不記錄
    ///
    /// - Throws: 建立或刪除暫存目錄失敗時丟出錯誤
    @Test
    func write_主要來源失敗_不執行第二個資料庫() async throws {
        let log = EventLog()
        let primaryFailure = Failure(resultCode: "saveFailed", isOutcomeUnknown: false)
        let primary: Service.Save = { _ throws(Failure) in
            throw primaryFailure
        }
        let secondary: Service.Save = { name in
            log.append("重做")
            return name
        }
        try await withPair(primary: primary, secondary: secondary) { pair, records in
            // When
            let error = await #expect(throws: Failure.self) {
                try await pair.write("save", describing: describe) { service throws(Failure) in
                    try await service.save("A1")
                }
            }
            await pair.mirroring.coordinator.waitUntilIdle()

            // Then
            #expect(error == primaryFailure)
            #expect(log.events == [])
            #expect(records.all == [])
        }
    }
}

// MARK: - Nested Types

private extension MirroredPairTests {

    /// 只有一個寫入操作的 Service
    struct Service: Sendable {

        /// 儲存名稱並回傳儲存後的內容
        typealias Save = @Sendable (String) async throws(Failure) -> String

        /// 儲存名稱
        let save: Save
    }

    /// 寫入失敗
    struct Failure: MirroredOperationError, Equatable {

        /// 失敗的代碼
        let resultCode: String

        /// 是否不能確定寫入有沒有完成
        let isOutcomeUnknown: Bool
    }

    /// 一次重做的紀錄
    struct Record: Equatable {

        /// 操作的名稱
        let operationName: String

        /// 重做的結果
        let outcome: MirroredWriteOutcome
    }

    /// 依順序收集重做的紀錄
    final class RecordLog: Sendable {

        /// 收集到的紀錄
        private let records = Mutex<[Record]>([])

        /// 目前收集到的紀錄
        var all: [Record] { records.withLock { $0 } }

        /// 加入一筆紀錄
        ///
        /// - Parameter record: 要加入的紀錄
        func append(_ record: Record) {
            records.withLock { $0.append(record) }
        }
    }
}

// MARK: - Private Method

private extension MirroredPairTests {

    /// 把回傳的名稱攤平成可以比較的欄位
    ///
    /// - Parameter name: 回傳的名稱
    /// - Returns: 可以比較的內容
    func describe(_ name: String) -> ReturnedContent {
        ReturnedContent(fields: ["name": .string(name)])
    }

    /// 以兩個假的 Service 組成一組已經開始重做的配對
    ///
    /// - Parameters:
    ///   - primary: 主要來源的寫入
    ///   - secondary: 第二個資料庫的寫入
    ///   - body: 使用這個配對的測試
    /// - Throws: 建立或刪除暫存目錄、或 `body` 失敗時丟出錯誤
    func withPair(
        primary: @escaping Service.Save,
        secondary: @escaping Service.Save,
        _ body: (MirroredPair<Service>, RecordLog) async throws -> Void
    ) async throws {
        let directory = try TemporaryLedgerDirectory()
        let records = RecordLog()
        let pair = MirroredPair(
            primary: Service(save: primary),
            secondary: Service(save: secondary),
            mirroring: LedgerMirroring(
                coordinator: LedgerWriteCoordinator(
                    stateStore: MigrationStateStoreTestSupport.makeStore(
                        in: directory.locations.rootDirectory
                    )
                ),
                environment: KotlinReference(
                    makeSharedEnvironment(configuration: directory.configuration())
                ),
                recordWrite: { operationName, outcome in
                    records.append(Record(operationName: operationName, outcome: outcome))
                }
            )
        )
        // 沒有序號檔時當成兩邊可能不同，要先結清才會開始重做
        let snapshot = await pair.mirroring.coordinator.takeSnapshot {}
        await pair.mirroring.coordinator.resume(settlingThrough: snapshot.baseline)
        try await body(pair, records)
        try await pair.mirroring.environment.object.close()
        try directory.remove()
    }
}
