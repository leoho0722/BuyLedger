//
//  LaunchPersistenceTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/24.
//

import Foundation
import SwiftData
import Testing

@testable import BuyLedger

/// 驗證啟動時開啟的資料庫交給 App 其他部分的內容
struct LaunchPersistenceTests {

    /// 驗證資料庫開得起來時，匯入使用同一個資料庫檔案
    ///
    /// - Throws: 暫存目錄建立失敗時丟出錯誤
    @Test
    func init_資料庫開得起來_匯入讀取同一個檔案() throws {
        // Given
        let directory = try makeDirectory()
        defer {
            try? FileManager.default.removeItem(at: directory) // 失敗可忽略，因為目錄名稱含 UUID，不影響其他測試
        }
        let storeURL = directory.appending(path: "BuyLedger.store")
        let bootstrap = TestContainerCreationLock.withLock {
            PersistenceContainer.makeBootstrap(storeURL: storeURL)
        }

        // When
        let persistence = LaunchPersistence(bootstrap: bootstrap)

        // Then
        #expect(persistence.container === bootstrap.container)
        #expect(persistence.status == .healthy)
        #expect(persistence.legacyStore == .file(storeURL))
    }

    // spectra-scenario: honest-state-feedback / Volatile fallback is never presented as normal operation
    /// 驗證資料庫打不開時狀態帶著原因，而且沒有可以匯入的資料庫
    ///
    /// - Throws: 暫存目錄或檔案建立失敗時丟出錯誤
    @Test
    func init_資料庫打不開_沒有可以匯入的資料庫() throws {
        // Given
        let directory = try makeDirectory()
        defer {
            try? FileManager.default.removeItem(at: directory) // 失敗可忽略，因為目錄名稱含 UUID，不影響其他測試
        }
        let blockedParent = directory.appending(path: "blocked-parent")
        try Data([0x01]).write(to: blockedParent)
        let bootstrap = TestContainerCreationLock.withLock {
            PersistenceContainer.makeBootstrap(
                storeURL: blockedParent.appending(path: "BuyLedger.store")
            )
        }

        // When
        let persistence = LaunchPersistence(bootstrap: bootstrap)

        // Then
        #expect(persistence.status == bootstrap.status)
        #expect(persistence.status != .healthy)
        #expect(persistence.legacyStore == nil)
    }

    // spectra-scenario: persistence-failure-recovery / A UI test launch does not open the production store
    // spectra-scenario: ui-test-launch-harness / UI test launch activates the harness
    /// 驗證 UI 測試的記憶體資料庫一律視為正常，匯入時不寫冷備份
    @Test
    func init_UI測試的記憶體資料庫_視為正常而且沒有檔案() {
        // Given
        let container = TestContainerCreationLock.withLock {
            PersistenceContainer.makeInMemory(for: .testing)
        }

        // When
        let persistence = LaunchPersistence(uiTestContainer: container, storeLocation: .inMemory)

        // Then
        #expect(persistence.container === container)
        #expect(persistence.status == .healthy)
        #expect(persistence.legacyStore == .inMemory)
    }

    /// 驗證 UI 測試使用檔案時，匯入讀取測試自己的檔案
    ///
    /// - Throws: 暫存目錄或容器建立失敗時丟出錯誤
    @Test
    func init_UI測試的檔案資料庫_匯入讀取測試的檔案() throws {
        // Given
        let directory = try makeDirectory()
        defer {
            try? FileManager.default.removeItem(at: directory) // 失敗可忽略，因為目錄名稱含 UUID，不影響其他測試
        }
        let storeURL = directory.appending(path: "ordersList.store")
        let container = try TestContainerCreationLock.withLock { () throws(PersistenceError) in
            try PersistenceContainer.makePersistentForTesting(storeURL: storeURL)
        }

        // When
        let persistence = LaunchPersistence(
            uiTestContainer: container,
            storeLocation: .directory(directory)
        )

        // Then
        #expect(persistence.legacyStore == .file(storeURL))
    }

    // spectra-scenario: order-write-integrity / Database instance is reused
    /// 驗證交給 App 的資料庫讀寫啟動時開啟的容器
    ///
    /// - Throws: 資料寫入或讀取失敗時丟出錯誤
    @Test
    func database_容器已有資料_讀到同一份資料() async throws {
        // Given
        let container = TestContainerCreationLock.withLock {
            PersistenceContainer.makeInMemory(for: .testing)
        }
        let context = ModelContext(container)
        context.insert(PaymentMethodRecord(name: "現金"))
        try context.save()
        let persistence = LaunchPersistence(uiTestContainer: container, storeLocation: .inMemory)

        // When
        let names = try await persistence.database.read { context throws(PersistenceError) in
            try PersistenceError.mapFetch {
                try context.fetch(FetchDescriptor<PaymentMethodRecord>()).map(\.name)
            }
        }

        // Then
        #expect(names == ["現金"])
    }
}

// MARK: - Private Method

private extension LaunchPersistenceTests {

    /// 建立這個測試專用的暫存目錄
    ///
    /// - Returns: 名稱含 UUID 的目錄
    /// - Throws: 目錄建立失敗時丟出錯誤
    func makeDirectory() throws -> URL {
        let directory = FileManager.default.temporaryDirectory
            .appending(path: "LaunchPersistenceTests-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        return directory
    }
}
