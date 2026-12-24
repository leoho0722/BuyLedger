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

    /// 驗證只在主要來源寫入並交回它的內容；以 SwiftData 為主時留下兩邊不同的紀錄
    ///
    /// - Parameter direction: 以哪一個資料庫為主
    /// - Throws: 建立或刪除暫存目錄、或寫入失敗時丟出錯誤
    @Test(arguments: MirrorDirection.allCases)
    func write_兩個方向_只在主要來源寫入(direction: MirrorDirection) async throws {
        // Given
        let log = EventLog()
        let legacy: Service.Save = { name in
            log.append("SwiftData")
            return "\(name)!"
        }
        let shared: Service.Save = { name in
            log.append("共用")
            return "\(name)?"
        }
        try await withPair(direction: direction, legacy: legacy, shared: shared) { pair in
            // When
            let value = try await pair.write { service throws(Failure) in
                try await service.save("A1")
            }
            await pair.mirroring.coordinator.waitUntilIdle()

            // Then
            #expect(value == (direction == .beforeSwitch ? "A1!" : "A1?"))
            #expect(log.events == [direction.storeNames[0]])
            #expect(
                pair.mirroring.coordinator.suspicion
                    == (direction == .beforeSwitch ? .lostWrites : nil)
            )
        }
    }

    /// 驗證主要來源失敗時丟出原本的錯誤，不改用另一個資料庫
    ///
    /// - Parameter direction: 以哪一個資料庫為主
    /// - Throws: 建立或刪除暫存目錄失敗時丟出錯誤
    @Test(arguments: MirrorDirection.allCases)
    func write_主要來源失敗_丟出原本的錯誤(direction: MirrorDirection) async throws {
        // Given
        let log = EventLog()
        let failure = Failure(resultCode: "saveFailed", isOutcomeUnknown: false)
        let failing: Service.Save = { _ throws(Failure) in
            throw failure
        }
        let recording: Service.Save = { name in
            log.append("寫入")
            return name
        }
        try await withPair(
            direction: direction,
            legacy: direction == .beforeSwitch ? failing : recording,
            shared: direction == .beforeSwitch ? recording : failing
        ) { pair in
            // When
            let error = await #expect(throws: Failure.self) {
                try await pair.write { service throws(Failure) in
                    try await service.save("A1")
                }
            }

            // Then
            #expect(error == failure)
            #expect(log.events == [])
            #expect(pair.mirroring.coordinator.suspicion == nil)
        }
    }

    /// 驗證讀取探針先讀主要來源，不同的欄位與方向無關
    ///
    /// - Parameter direction: 以哪一個資料庫為主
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
        ) { pair in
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

    /// 以兩個假的 Service 組成一組沒有疑點的配對
    ///
    /// - Parameters:
    ///   - direction: 以哪一個資料庫為主
    ///   - legacy: SwiftData 的寫入
    ///   - shared: 共用資料庫的寫入
    ///   - body: 使用這個配對的測試
    /// - Throws: 建立或刪除暫存目錄、或 `body` 失敗時丟出錯誤
    func withPair(
        direction: MirrorDirection,
        legacy: @escaping Service.Save,
        shared: @escaping Service.Save,
        _ body: (MirroredPair<Service>) async throws -> Void
    ) async throws {
        try await SharedLedgerTestSupport.withMirroring(direction: direction) { mirroring, _ in
            let pair = MirroredPair(
                legacy: Service(save: legacy),
                shared: Service(save: shared),
                mirroring: mirroring
            )
            try await body(pair)
        }
    }
}
