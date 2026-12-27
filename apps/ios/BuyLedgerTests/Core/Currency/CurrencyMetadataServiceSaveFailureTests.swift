//
//  CurrencyMetadataServiceSaveFailureTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/9/30.
//

import BuyLedgerShared
import BuyLedgerSharedMigration
import Foundation
import SQLite3
import Testing

@testable import BuyLedger

/// `CurrencyMetadataService` 的單元測試，涵蓋快取寫入失敗
struct CurrencyMetadataServiceSaveFailureTests {

    // spectra-scenario: persistence-error-contract / A combined service exposes its complete error union / Distinguishing API and cache failures
    // spectra-scenario: persistence-error-contract / A combined service exposes its complete error union
    // spectra-scenario: persistence-error-contract / A cache failure is not classified as an API failure
    // spectra-scenario: persistence-error-contract / A cache failure is not classified as an API failure / Cache save failure
    // spectra-scenario: persistence-error-contract / A combined service exposes its complete error union
    // spectra-scenario: persistence-error-contract / A combined service exposes its complete error union / Distinguishing API and cache failures
    /// 驗證快取過期後寫入失敗時，丟出持久化儲存錯誤而非 API 錯誤，底層錯誤是共用資料庫確定沒有寫入的失敗，且舊快取原樣保留
    ///
    /// - Throws: 建立共用資料庫或快取失敗時丟出持久化錯誤；未取得預期的儲存錯誤時丟出測試斷言錯誤；讀回快取失敗時丟出讀取錯誤
    @Test
    func refreshIfStale_快取寫入失敗_丟出持久化儲存錯誤並保留舊快取() async throws {
        // Given
        let directory = try TemporaryLedgerDirectory()
        let environment = KotlinReference(SharedLedgerTestSupport.makeEnvironment(in: directory))
        _ = try await environment.object.makeLegacyImportSession().begin()
        let cache = SharedCurrencyCache(environment: environment)
        try await cache.replaceAll(
            ["TWD", "USD"],
            updatedAt: Date(timeIntervalSince1970: 1_700_000_000)
        )
        try rejectCurrencies(in: directory)
        let responseJSON = #"{"updatedAt":1700000000,"codes":["JPY"]}"#
        let responseBody = Data(responseJSON.utf8)
        let httpClient = MockHTTPClient()
        httpClient.dataResult = .success(
            try CurrencyMetadataServiceTestSupport.makeHTTPResponse(body: responseBody)
        )
        let service = CurrencyMetadataServiceTestSupport.makeService(
            environment: environment,
            httpClient: httpClient,
            now: Date(timeIntervalSince1970: 1_700_000_100)
        )
        var actualError: CurrencyMetadataServiceError?

        // When
        do throws(CurrencyMetadataServiceError) {
            _ = try await service.refreshIfStale(0)
        } catch {
            actualError = error
        }

        // Then
        let error = try #require(actualError)
        let actualUnderlying: (any Error & Sendable)?
        switch error {
        case .persistence(.storage(.saveFailed(let underlying))):
            actualUnderlying = underlying

        case .persistence(.storage(.fetchFailed)), .persistence(.emptyCodeList), .api,
                .persistence(.storage(.containerCreationFailed)):
            actualUnderlying = nil
        }
        let underlying = try #require(actualUnderlying as? SharedLedgerError)
        let remainingCodes = try await service.fetchCodes()
        #expect(!underlying.isOutcomeUnknown)
        #expect(httpClient.dataCallCount == 1)
        #expect(remainingCodes == [CurrencyCode(rawValue: "TWD"), .usd])
        try await environment.object.close()
        try directory.remove()
    }
}

// MARK: - Private Method

private extension CurrencyMetadataServiceSaveFailureTests {

    /// 讓共用資料庫不能新增幣別，刪除既有的幣別照常
    ///
    /// - Parameter directory: 共用資料庫所在的暫存目錄
    /// - Throws: 開啟資料庫或寫入失敗時丟出錯誤
    func rejectCurrencies(in directory: TemporaryLedgerDirectory) throws {
        _ = try SQLiteTestDatabase.firstColumnValues(
            of: """
            CREATE TRIGGER rejectCurrencies BEFORE INSERT ON CurrencyMetadata
            BEGIN SELECT RAISE(ABORT, 'rejected'); END
            """,
            at: directory.locations.sharedDatabaseDirectory.appending(path: "BuyLedger-shared.db"),
            flags: SQLITE_OPEN_READWRITE
        )
    }
}
