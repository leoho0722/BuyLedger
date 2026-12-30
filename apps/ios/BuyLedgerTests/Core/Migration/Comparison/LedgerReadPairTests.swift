//
//  LedgerReadPairTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/24.
//

import Testing

@testable import BuyLedger

/// `LedgerReadPair` 的單元測試
struct LedgerReadPairTests {

    /// 驗證先讀 SwiftData、之後才讀共用資料庫，內容不同時列出欄位
    ///
    /// - Throws: 讀取失敗時丟出 `PersistenceError`
    @Test
    func readProbe_兩邊內容不同_先讀SwiftData並列出欄位() async throws {
        // Given
        let log = EventLog()
        let probe = makeProbe(
            legacy: { name in
                log.append("SwiftData")
                return "\(name)!"
            },
            shared: { name in
                log.append("共用")
                return "\(name)?"
            }
        )

        // When
        let compareShared = try await probe.readLegacy()
        let eventsAfterLegacy = log.events
        let outcome = await compareShared()

        // Then
        let difference = ReturnedContentDifference(
            legacyCode: "succeeded",
            sharedCode: "succeeded",
            fieldNames: ["name"]
        )
        #expect(eventsAfterLegacy == ["SwiftData"])
        #expect(log.events == ["SwiftData", "共用"])
        #expect(outcome == .different(difference))
    }

    /// 驗證兩邊讀出相同的內容時沒有差異
    ///
    /// - Throws: 讀取失敗時丟出 `PersistenceError`
    @Test
    func readProbe_兩邊內容相同_沒有差異() async throws {
        // Given
        let probe = makeProbe(legacy: { $0 }, shared: { $0 })

        // When
        let outcome = try await probe.readLegacy()()

        // Then
        #expect(outcome == .same)
    }

    /// 驗證共用資料庫讀取失敗時算不同，等待途中取消時結果不明
    ///
    /// - Parameters:
    ///   - error: 共用資料庫丟出的錯誤
    ///   - expected: 預期的結果
    /// - Throws: SwiftData 讀取失敗時丟出 `PersistenceError`
    @Test(arguments: LedgerReadPairTests.failureCases)
    func readProbe_共用資料庫讀取失敗_依能否確定結果區分(
        error: SharedLedgerError,
        expected: LedgerReadOutcome
    ) async throws {
        // Given
        let probe = makeProbe(
            legacy: { $0 },
            shared: { _ throws(PersistenceError) in
                throw .fetchFailed(underlying: error)
            }
        )

        // When
        let outcome = try await probe.readLegacy()()

        // Then
        #expect(outcome == expected)
    }
}

// MARK: - Nested Types

private extension LedgerReadPairTests {

    /// 只有一個讀取操作的一組讀取
    struct Reads: Sendable {

        /// 以編號讀出名稱
        typealias Fetch = @Sendable (String) async throws(PersistenceError) -> String

        /// 讀出名稱
        let fetch: Fetch
    }
}

// MARK: - Computed Properties

private extension LedgerReadPairTests {

    /// 共用資料庫的失敗與預期的結果
    static var failureCases: [(SharedLedgerError, LedgerReadOutcome)] {
        let failure = SharedLedgerError.failed(diagnosticCode: "databaseUnavailable")
        let difference = ReturnedContentDifference(
            legacyCode: "succeeded",
            sharedCode: PersistenceError.fetchFailed(underlying: failure).resultCode,
            fieldNames: []
        )
        return [
            (failure, .different(difference)),
            (.interrupted, .unknown),
        ]
    }
}

// MARK: - Private Method

private extension LedgerReadPairTests {

    /// 以兩個假的讀取操作建立探針
    ///
    /// - Parameters:
    ///   - legacy: SwiftData 的讀取
    ///   - shared: 共用資料庫的讀取
    /// - Returns: 讀取探針
    func makeProbe(
        legacy: @escaping Reads.Fetch,
        shared: @escaping Reads.Fetch
    ) -> LedgerReadProbe {
        LedgerReadPair(legacy: Reads(fetch: legacy), shared: Reads(fetch: shared)).readProbe(
            "fetch",
            describing: { ReturnedContent(fields: ["name": .string($0)]) },
            { reads throws(PersistenceError) in
                try await reads.fetch("A1")
            }
        )
    }
}
