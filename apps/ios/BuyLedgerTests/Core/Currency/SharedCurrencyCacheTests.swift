//
//  SharedCurrencyCacheTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/24.
//

import BuyLedgerShared
import Foundation
import Testing

@testable import BuyLedger

/// `SharedCurrencyCache` 的單元測試，使用真的共用資料庫
struct SharedCurrencyCacheTests {

    /// 驗證取代快取後讀回新的內容，沒有快取時是空的
    ///
    /// - Throws: 建立或使用共用資料庫失敗時丟出錯誤
    @Test
    func replaceAll_已有快取_讀回新的內容() async throws {
        try await SharedLedgerTestSupport.withLedger { environment in
            // Given
            let updatedAt = Date(timeIntervalSince1970: 1_700_000_000)
            let cache = SharedCurrencyCache(environment: environment)
            let initialContent = try await cache.fetch()
            try await cache.replaceAll(["JPY", "TWD"], updatedAt: .distantPast)

            // When
            try await cache.replaceAll(["TWD", "USD"], updatedAt: updatedAt)

            // Then
            let content = try await cache.fetch()
            #expect(initialContent == CurrencyCacheContent(codes: [], updatedAt: nil))
            #expect(
                content == CurrencyCacheContent(codes: ["TWD", "USD"], updatedAt: updatedAt)
            )
        }
    }

    /// 驗證只有這裡的快取是空的或比較舊時才複製，重做一次的結果相同
    ///
    /// - Parameter copy: 兩邊的快取與預期的結果
    /// - Throws: 建立或使用任何一個資料庫失敗時丟出錯誤
    @Test(arguments: [
        CacheCopy(
            testDescription: "這裡是空的",
            source: ["TWD", "USD"],
            current: [],
            secondsOlderThanSource: 0,
            expected: ["TWD", "USD"]
        ),
        CacheCopy(
            testDescription: "這裡比較舊",
            source: ["TWD", "USD"],
            current: ["JPY"],
            secondsOlderThanSource: 60,
            expected: ["TWD", "USD"]
        ),
        CacheCopy(
            testDescription: "這裡比較新",
            source: ["TWD", "USD"],
            current: ["JPY"],
            secondsOlderThanSource: -60,
            expected: ["JPY"]
        ),
        CacheCopy(
            testDescription: "另一份是空的",
            source: [],
            current: ["JPY"],
            secondsOlderThanSource: 60,
            expected: ["JPY"]
        ),
    ])
    func copy_兩份快取_保留比較新的一份(copy: CacheCopy) async throws {
        try await SharedLedgerTestSupport.withLedger { environment in
            // Given
            let updatedAt = Date(timeIntervalSince1970: 1_700_000_000)
            let source = SwiftDataCurrencyCache(
                database: BuyLedgerDatabaseTestSupport.makeInMemoryDatabase()
            )
            try await source.replaceAll(copy.source, updatedAt: updatedAt)
            let cache = SharedCurrencyCache(environment: environment)
            if !copy.current.isEmpty {
                try await cache.replaceAll(
                    copy.current,
                    updatedAt: updatedAt.addingTimeInterval(-copy.secondsOlderThanSource)
                )
            }

            // When
            try await cache.copy(from: source)
            let codesAfterFirstCopy = try await cache.fetch().codes
            try await cache.copy(from: source)

            // Then
            #expect(codesAfterFirstCopy == copy.expected)
            #expect(try await cache.fetch().codes == copy.expected)
        }
    }

    /// 驗證資料庫沒有開啟時讀取與寫入都失敗，並保留失敗的代碼
    ///
    /// - Throws: 建立或刪除暫存目錄失敗時丟出錯誤
    @Test
    func cache_資料庫沒有開啟_回報無法使用() async throws {
        // Given
        let directory = try TemporaryLedgerDirectory()
        let environment = KotlinReference(
            SharedLedgerTestSupport.makeEnvironment(in: directory)
        )
        let cache = SharedCurrencyCache(environment: environment)

        // When
        let errors = [
            await #expect(throws: PersistenceError.self) {
                try await cache.fetch()
            },
            await #expect(throws: PersistenceError.self) {
                try await cache.replaceAll(
                    ["TWD"],
                    updatedAt: Date(timeIntervalSince1970: 1_700_000_000)
                )
            },
        ]

        // Then
        #expect(errors.map { $0?.resultCode } == ["databaseUnavailable", "databaseUnavailable"])
        try await environment.object.close()
        try directory.remove()
    }
}

// MARK: - Nested Types

extension SharedCurrencyCacheTests {

    /// 一組要複製的快取
    struct CacheCopy: CustomTestStringConvertible, Sendable {

        /// 顯示在測試結果的說明
        let testDescription: String

        /// 另一份快取的幣別
        let source: [String]

        /// 共用資料庫目前的幣別，空的代表沒有快取
        let current: [String]

        /// 共用資料庫的快取比另一份舊幾秒，負的代表比較新
        let secondsOlderThanSource: TimeInterval

        /// 複製之後共用資料庫的幣別
        let expected: [String]
    }
}
