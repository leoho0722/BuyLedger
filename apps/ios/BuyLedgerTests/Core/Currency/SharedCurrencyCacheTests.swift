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
        try await SharedTestLedger().withEnvironment { environment in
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
            #expect(content == CurrencyCacheContent(codes: ["TWD", "USD"], updatedAt: updatedAt))
        }
    }

    // spectra-scenario: persistence-error-contract / A read failure is classified as a fetch failure
    // spectra-scenario: persistence-error-contract / A persistence-only operation exposes the persistence error type
    /// 驗證資料庫沒有開啟時，讀取歸類為讀取失敗、寫入歸類為寫入失敗，並保留共用模組的代碼
    ///
    /// - Throws: 建立或刪除暫存目錄失敗時丟出錯誤
    @Test
    func cache_資料庫沒有開啟_依讀寫分類並保留代碼() async throws {
        // Given
        let directory = try TemporaryLedgerDirectory()
        let environment = KotlinReference(
            SharedLedgerTestSupport().makeEnvironment(in: directory)
        )
        let cache = SharedCurrencyCache(environment: environment)

        // When
        let readError = await #expect(throws: PersistenceError.self) {
            try await cache.fetch()
        }
        let writeError = await #expect(throws: PersistenceError.self) {
            try await cache.replaceAll(
                ["TWD"],
                updatedAt: Date(timeIntervalSince1970: 1_700_000_000)
            )
        }

        // Then
        var underlyingErrors: [SharedLedgerError?] = []
        if case .fetchFailed(let underlying) = readError {
            underlyingErrors.append(underlying as? SharedLedgerError)
        }
        if case .saveFailed(let underlying) = writeError {
            underlyingErrors.append(underlying as? SharedLedgerError)
        }
        let expected = SharedLedgerError.failed(diagnosticCode: "databaseUnavailable")
        #expect(underlyingErrors == [expected, expected])
        try await environment.object.close()
        try directory.remove()
    }
}
