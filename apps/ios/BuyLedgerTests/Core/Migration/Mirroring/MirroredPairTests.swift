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
                try await service.fetch("A1")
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

    /// 只有一個讀取操作的 Service
    struct Service: Sendable {

        /// 以編號讀出名稱
        typealias Fetch = @Sendable (String) async throws(PersistenceError) -> String

        /// 讀出名稱
        let fetch: Fetch
    }
}

// MARK: - Private Method

private extension MirroredPairTests {

    /// 把讀出的名稱攤平成可以比較的欄位
    ///
    /// - Parameter name: 讀出的名稱
    /// - Returns: 可以比較的內容
    func describe(_ name: String) -> ReturnedContent {
        ReturnedContent(fields: ["name": .string(name)])
    }

    /// 以兩個假的 Service 組成一組配對
    ///
    /// - Parameters:
    ///   - direction: 以哪一個資料庫為主
    ///   - legacy: SwiftData 的讀取
    ///   - shared: 共用資料庫的讀取
    ///   - body: 使用這個配對的測試
    /// - Throws: 建立或刪除暫存目錄、或 `body` 失敗時丟出錯誤
    func withPair(
        direction: MirrorDirection,
        legacy: @escaping Service.Fetch,
        shared: @escaping Service.Fetch,
        _ body: (MirroredPair<Service>) async throws -> Void
    ) async throws {
        try await SharedLedgerTestSupport.withMirroring(direction: direction) { mirroring, _ in
            let pair = MirroredPair(
                legacy: Service(fetch: legacy),
                shared: Service(fetch: shared),
                mirroring: mirroring
            )
            try await body(pair)
        }
    }
}
