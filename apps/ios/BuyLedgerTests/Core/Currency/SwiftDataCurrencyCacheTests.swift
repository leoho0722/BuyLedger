//
//  SwiftDataCurrencyCacheTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import CoreData
import Foundation
import SwiftData
import Testing

@testable import BuyLedger

/// `SwiftDataCurrencyCache` 的單元測試；Preview 使用它，切換時也從它複製快取
struct SwiftDataCurrencyCacheTests {

    // MARK: - Properties

    /// 快取的更新時間
    private let updatedAt = Date(timeIntervalSince1970: 1_700_000_000)

    // spectra-scenario: persistence-error-contract / Successful persistence behavior remains unchanged
    // spectra-scenario: persistence-error-contract / Successful persistence behavior remains unchanged / Successful replacement of the currency cache
    /// 驗證取代快取後只讀回新的內容，沒有快取時是空的
    ///
    /// - Throws: 讀寫快取失敗時丟出持久化錯誤
    @Test("取代既有快取後只讀回新的內容")
    func replaceAll_已有快取_讀回新的內容() async throws {
        // Given
        let cache = SwiftDataCurrencyCache(
            database: BuyLedgerDatabaseTestSupport.makeInMemoryDatabase()
        )
        let initialContent = try await cache.fetch()
        try await cache.replaceAll(["JPY", "TWD"], updatedAt: .distantPast)

        // When
        try await cache.replaceAll(["TWD", "USD"], updatedAt: updatedAt)

        // Then
        let content = try await cache.fetch()
        #expect(initialContent == CurrencyCacheContent(codes: [], updatedAt: nil))
        #expect(content.codes.sorted() == ["TWD", "USD"])
        #expect(content.updatedAt == updatedAt)
    }

    // spectra-scenario: persistence-error-contract / A failed transactional write leaves no pending mutation
    // spectra-scenario: persistence-error-contract / A failed transactional write leaves no pending mutation / Replacing the currency cache is discarded
    // spectra-scenario: persistence-error-contract / A save failure is classified as a save failure
    // spectra-scenario: persistence-error-contract / A save failure is classified as a save failure / Saving a currency cache that SwiftData rejects
    /// 驗證儲存失敗時丟出儲存錯誤，底層錯誤為 `NSCocoaErrorDomain` 的關聯數量超過上限，且舊快取原樣保留
    ///
    /// - Throws: 建立磁碟資料庫或快取失敗時丟出持久化錯誤；未取得預期的儲存錯誤時丟出測試斷言錯誤
    @Test("儲存失敗時丟出儲存錯誤並保留舊快取")
    func replaceAll_儲存失敗_丟出儲存錯誤並保留舊快取() async throws {
        // Given
        let fixture = try makeDiskFixture()
        defer {
            BuyLedgerDatabaseTestSupport.removeTemporaryDirectory(at: fixture.directoryURL)
        }
        let database = BuyLedgerDatabaseTestSupport.makeDatabase(with: fixture)
        let cache = SwiftDataCurrencyCache(database: database)
        try await cache.replaceAll(["TWD", "USD"], updatedAt: updatedAt)
        let mock = MockBuyLedgerDatabase(database: database)
        mock.mode = .saveFailureAfterBody

        // When
        let error = await #expect(throws: PersistenceError.self) {
            try await SwiftDataCurrencyCache(database: mock)
                .replaceAll(["JPY"], updatedAt: updatedAt.addingTimeInterval(100))
        }

        // Then
        let underlying: (any Error & Sendable)?
        switch error {
        case .saveFailed(let actualUnderlying):
            underlying = actualUnderlying

        case .fetchFailed, .containerCreationFailed, nil:
            underlying = nil
        }
        let underlyingError = try #require(underlying) as NSError
        let content = try await cache.fetch()
        #expect(underlyingError.domain == NSCocoaErrorDomain)
        #expect(underlyingError.code == NSValidationRelationshipExceedsMaximumCountError)
        #expect(content.codes.sorted() == ["TWD", "USD"])
        #expect(content.updatedAt == updatedAt)
    }
}

// MARK: - Private Method

private extension SwiftDataCurrencyCacheTests {

    /// 建立含幣別快取與探測模型的暫存磁碟 store，供 `.saveFailureAfterBody` 觸發真的儲存失敗
    ///
    /// - Returns: 含暫存容器與目錄的 fixture
    /// - Throws: 暫存目錄或 `ModelContainer` 建立失敗時丟出底層 API 錯誤
    func makeDiskFixture() throws -> ResidueProbeModels.DiskFixture {
        let directoryURL = FileManager.default.temporaryDirectory
            .appendingPathComponent(
                "BuyLedgerCurrencyCacheProbe-\(UUID().uuidString)",
                isDirectory: true
            )
        try FileManager.default.createDirectory(at: directoryURL, withIntermediateDirectories: true)
        let schema = Schema([
            CurrencyMetadataRecord.self,
            ResidueProbeModels.ResidueProbeParent.self,
            ResidueProbeModels.ResidueProbeChild.self,
        ])
        let configuration = ModelConfiguration(
            url: ResidueProbeModels.storeURL(in: directoryURL),
            cloudKitDatabase: .none
        )
        let container = try TestContainerCreationLock.withLock {
            try ModelContainer(for: schema, configurations: [configuration])
        }
        return ResidueProbeModels.DiskFixture(container: container, directoryURL: directoryURL)
    }
}
