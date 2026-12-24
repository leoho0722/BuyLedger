//
//  MirroredPairTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/24.
//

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
        try await withPair(legacy: { "\($0)!" }, shared: { "\($0)!" }) { pair, records in
            // When
            let value = try await pair.write("save", describing: describe) { service throws(Failure) in
                try await service.save("A1")
            }
            await pair.mirroring.coordinator.waitUntilIdle()

            // Then
            #expect(value == "A1!")
            #expect(records.entries == [MirroredWriteLog.Entry(operationName: "save", outcome: .same)])
        }
    }

    /// 驗證回傳內容不同時記下欄位的名稱，呼叫端仍收到主要來源的內容
    ///
    /// - Throws: 建立或刪除暫存目錄失敗時丟出錯誤
    @Test
    func write_回傳內容不同_記錄欄位的名稱() async throws {
        try await withPair(legacy: { "\($0)!" }, shared: { "\($0)?" }) { pair, records in
            // When
            let value = try await pair.write("save", describing: describe) { service throws(Failure) in
                try await service.save("A1")
            }
            await pair.mirroring.coordinator.waitUntilIdle()

            // Then
            let difference = ReturnedContentDifference(
                legacyCode: "succeeded",
                sharedCode: "succeeded",
                fieldNames: ["name"]
            )
            #expect(value == "A1!")
            #expect(records.entries == [MirroredWriteLog.Entry(operationName: "save", outcome: .different(difference))])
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
        try await withPair(legacy: { $0 }, shared: secondary) { pair, records in
            // When
            try await pair.write("remove") { service throws(Failure) in
                _ = try await service.save("A1")
            }
            await pair.mirroring.coordinator.waitUntilIdle()

            // Then
            let difference = ReturnedContentDifference(
                legacyCode: "succeeded",
                sharedCode: "saveFailed",
                fieldNames: []
            )
            #expect(
                records.entries == [MirroredWriteLog.Entry(operationName: "remove", outcome: .different(difference))]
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
        try await withPair(legacy: { $0 }, shared: secondary) { pair, records in
            // When
            try await pair.write("remove") { service throws(Failure) in
                _ = try await service.save("A1")
            }
            await pair.mirroring.coordinator.waitUntilIdle()

            // Then
            #expect(records.entries == [MirroredWriteLog.Entry(operationName: "remove", outcome: .unknown)])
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
        try await withPair(legacy: primary, shared: secondary) { pair, records in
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
            #expect(records.entries == [])
        }
    }

    // MARK: - 切換之後

    /// 驗證以共用資料庫為主時先寫入它，呼叫端收到它的內容，問題紀錄仍然先列 SwiftData 的結果
    ///
    /// - Throws: 建立或刪除暫存目錄失敗時丟出錯誤
    @Test
    func write_以共用資料庫為主_先寫共用資料庫() async throws {
        let log = EventLog()
        let legacy: Service.Save = { _ throws(Failure) in
            log.append("SwiftData")
            throw Failure(resultCode: "saveFailed", isOutcomeUnknown: false)
        }
        let shared: Service.Save = { name in
            log.append("共用")
            return "\(name)!"
        }
        try await withPair(direction: .afterSwitch, legacy: legacy, shared: shared) {
            pair, records in
            // When
            let value = try await pair.write("save", describing: describe) {
                service throws(Failure) in
                try await service.save("A1")
            }
            await pair.mirroring.coordinator.waitUntilIdle()

            // Then
            let difference = ReturnedContentDifference(
                legacyCode: "saveFailed",
                sharedCode: "succeeded",
                fieldNames: []
            )
            #expect(value == "A1!")
            #expect(log.events == ["共用", "SwiftData"])
            #expect(
                records.entries == [
                    MirroredWriteLog.Entry(
                        operationName: "save",
                        outcome: .different(difference)
                    ),
                ]
            )
        }
    }

    /// 驗證主要來源可能已經寫入卻交回失敗時，呼叫端收到原本的錯誤，並記成不明以要求比對
    ///
    /// - Throws: 建立或刪除暫存目錄失敗時丟出錯誤
    @Test
    func write_主要來源的結果不明_記成不明並丟出錯誤() async throws {
        let primaryFailure = Failure(resultCode: "interrupted", isOutcomeUnknown: true)
        let shared: Service.Save = { _ throws(Failure) in
            throw primaryFailure
        }
        try await withPair(direction: .afterSwitch, legacy: { $0 }, shared: shared) {
            pair, records in
            // When
            let error = await #expect(throws: Failure.self) {
                try await pair.write("save", describing: describe) { service throws(Failure) in
                    try await service.save("A1")
                }
            }
            await pair.mirroring.coordinator.waitUntilIdle()

            // Then
            #expect(error == primaryFailure)
            #expect(
                records.entries
                    == [MirroredWriteLog.Entry(operationName: "save", outcome: .unknown)]
            )
            #expect(pair.mirroring.coordinator.suspicion == .lostWrites)
        }
    }

    /// 驗證讀取探針先讀主要來源，不同的欄位與方向無關
    ///
    /// - Parameter direction: 雙寫的方向
    /// - Throws: 建立或刪除暫存目錄、或讀取失敗時丟出錯誤
    @Test(arguments: MirrorDirection.allCases)
    func readProbe_兩個方向_先讀主要來源(direction: MirrorDirection) async throws {
        let log = EventLog()
        try await withPair(
            direction: direction,
            legacy: { name in
                log.append("SwiftData")
                return "\(name)!"
            },
            shared: { name in
                log.append("共用")
                return "\(name)?"
            }
        ) { pair, _ in
            // Given
            let probe = pair.readProbe("fetch", describing: describe) {
                service throws(PersistenceError) in
                do throws(Failure) {
                    return try await service.save("A1")
                } catch {
                    throw .fetchFailed(underlying: error)
                }
            }

            // When
            let compareSecondary = try await probe.readPrimary()
            let eventsAfterPrimary = log.events
            let outcome = await compareSecondary()

            // Then
            let difference = ReturnedContentDifference(
                legacyCode: "succeeded",
                sharedCode: "succeeded",
                fieldNames: ["name"]
            )
            #expect(eventsAfterPrimary == [direction.storeNames[0]])
            #expect(log.events == direction.storeNames)
            #expect(outcome == .different(difference))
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
    ///   - direction: 雙寫的方向
    ///   - legacy: SwiftData 的寫入
    ///   - shared: 共用資料庫的寫入
    ///   - body: 使用這個配對的測試
    /// - Throws: 建立或刪除暫存目錄、或 `body` 失敗時丟出錯誤
    func withPair(
        direction: MirrorDirection = .beforeSwitch,
        legacy: @escaping Service.Save,
        shared: @escaping Service.Save,
        _ body: (MirroredPair<Service>, MirroredWriteLog) async throws -> Void
    ) async throws {
        try await SharedLedgerTestSupport.withMirroring(direction: direction) { mirroring, log in
            let pair = MirroredPair(
                legacy: Service(save: legacy),
                shared: Service(save: shared),
                mirroring: mirroring
            )
            try await body(pair, log)
        }
    }
}
