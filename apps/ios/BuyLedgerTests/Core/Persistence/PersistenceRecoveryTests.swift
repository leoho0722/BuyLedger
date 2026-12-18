//
//  PersistenceRecoveryTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/7/26.
//

import Foundation
import SwiftData
import Testing

@testable import BuyLedger

/// `PersistenceRecoveryError` 與 `PersistenceContainer` 的單元測試，涵蓋復原錯誤說明與容器建立
struct PersistenceRecoveryTests {

    // MARK: - Properties

    /// 測試專用的暫存根目錄
    private let testRoot = FileManager.default.temporaryDirectory
        .appendingPathComponent("BuyLedgerPersistenceRecoveryTests", isDirectory: true)

    // spectra-scenario: persistence-error-contract / The failure screen still shows a readable reason
    /// 驗證 `.directoryCreationFailed` 含底層錯誤時，`errorDescription` 保留底層說明
    ///
    /// - Note: 底層說明為「Recovery directory is unavailable.」
    @Test
    func errorDescription_復原錯誤包含底層原因_回傳底層本地化說明() {
        // Given
        let sourceError = NSError(
            domain: "com.leoho.BuyLedger.recovery-test",
            code: 2,
            userInfo: [NSLocalizedDescriptionKey: "Recovery directory is unavailable."]
        )
        let error = PersistenceRecoveryError.directoryCreationFailed(underlying: sourceError)

        // When
        let actualDescription = error.errorDescription

        // Then
        #expect(actualDescription == "Recovery directory is unavailable.")
    }

    // spectra-scenario: schema-migration-plan / Store below the floor has no migration path
    // spectra-scenario: schema-migration-plan / Persistence fallback preserves an unmigratable store
    /// 驗證舊版 schema 無法遷移時，以 `degraded` 狀態啟動，且來源 store 原地完整保留
    ///
    /// - Throws: 測試目錄建立、舊版資料庫建立或檔案讀取失敗時丟出錯誤；建立後檔案組合不符時由 `#require` 丟出
    @Test
    func makeBootstrapForTesting_資料庫無法遷移_原地保留資料庫() throws {
        // Given
        let sourceDirectory = try prepareDirectory(named: "below-migration-floor")
        let storeURL = sourceDirectory.appendingPathComponent("BuyLedger.store")
        let schema = Schema(versionedSchema: Self.BelowMigrationFloorSchema.self)
        let configuration = ModelConfiguration(
            schema: schema,
            url: storeURL,
            cloudKitDatabase: .none
        )
        let sourceContainer = try TestContainerCreationLock.withLock {
            try ModelContainer(for: schema, configurations: configuration)
        }
        let context = ModelContext(sourceContainer)
        context.insert(Self.BelowMigrationFloorSchema.LegacyRecord(value: "legacy"))
        try context.save()

        let originalFiles = try storeFiles(in: sourceDirectory)
        let expectedNames: Set<String> = [
            "BuyLedger.store",
            "BuyLedger.store-wal",
            "BuyLedger.store-shm",
        ]
        try #require(Set(originalFiles.keys) == expectedNames)

        // When
        let bootstrap = TestContainerCreationLock.withLock {
            PersistenceContainer.makeBootstrapForTesting(storeURL: storeURL)
        }

        // Then
        let preservedFiles = try storeFiles(in: sourceDirectory)
        let sourceContents = try FileManager.default.contentsOfDirectory(
            atPath: sourceDirectory.path
        )
        #expect(bootstrap.status != .healthy)
        #expect(preservedFiles == originalFiles)
        #expect(!sourceContents.contains { $0.hasPrefix("Recovered-") })

        // 保留容器以避免 SQLite 釋放時 checkpoint 並刪除 -wal／-shm，造成檔案比對失真
        withExtendedLifetime(sourceContainer) {}
    }

    /// 驗證連續取用 `bootstrap` 都回傳同一個 `ModelContainer`，容器在 process 內只建立一次
    @Test
    func bootstrap_連續存取_回傳同一容器() {
        // Given

        // When
        let (first, second) = TestContainerCreationLock.withLock {
            (PersistenceContainer.bootstrap.container, PersistenceContainer.bootstrap.container)
        }

        // Then
        #expect(first === second)
    }

    /// 驗證資料庫父目錄不存在時，建立目錄並回傳持久化容器
    ///
    /// - Throws: 資料庫資料夾或容器建立失敗時丟出持久化容器建立錯誤
    @Test
    func makePersistentForTesting_資料庫目錄不存在_建立目錄並回傳容器() throws {
        // Given
        let root = testRoot.appendingPathComponent(
            "creates-missing-store-directory-\(UUID().uuidString)",
            isDirectory: true
        )
        let storeURL = root
            .appendingPathComponent("nested", isDirectory: true)
            .appendingPathComponent("BuyLedger.store")
        defer {
            try? FileManager.default.removeItem(at: root) // 失敗可忽略，因為目錄名稱含 UUID，不影響其他測試
        }

        // When
        let container = try TestContainerCreationLock.withLock { () throws(PersistenceError) in
            try PersistenceContainer.makePersistentForTesting(storeURL: storeURL)
        }

        // Then
        #expect(FileManager.default.fileExists(atPath: storeURL.deletingLastPathComponent().path))
        withExtendedLifetime(container) {}
    }

    /// 驗證父路徑是檔案時，建立持久化容器失敗並分類為 `containerCreationFailed`
    ///
    /// - Throws: 測試檔案建立失敗，或未取得預期錯誤時由 `#require` 丟出錯誤
    @Test
    func makePersistentForTesting_父路徑是檔案_回報容器建立錯誤() throws {
        // Given
        let root = try prepareDirectory(named: "container-parent-is-file")
        let blockedParent = root.appendingPathComponent("blocked-parent")
        try Data([0x01]).write(to: blockedParent)
        let storeURL = blockedParent.appendingPathComponent("BuyLedger.store")
        defer {
            try? FileManager.default.removeItem(at: root) // 失敗可忽略，因為目錄名稱含序號，不影響其他測試
        }
        var actualError: PersistenceError?

        // When
        do {
            _ = try TestContainerCreationLock.withLock { () throws(PersistenceError) in
                try PersistenceContainer.makePersistentForTesting(storeURL: storeURL)
            }
        } catch {
            actualError = error
        }

        // Then
        let error = try #require(actualError)
        let actualCocoaError: NSError?
        switch error {
        case .containerCreationFailed(let underlying):
            actualCocoaError = underlying as NSError

        case .fetchFailed, .saveFailed:
            actualCocoaError = nil
        }
        let cocoaError = try #require(actualCocoaError)
        #expect(cocoaError.domain == NSCocoaErrorDomain)
        #expect(cocoaError.code == NSFileWriteFileExistsError)
    }
}

// MARK: - Nested Types

extension PersistenceRecoveryTests {

    /// 版本低於 migration floor 的舊版 schema
    ///
    /// - Note: `@Model` 巨集展開在檔案層級，巢狀型別不能是 `private`
    enum BelowMigrationFloorSchema: VersionedSchema {

        /// 舊版 store 唯一的資料表，用來寫入一筆舊資料
        @Model
        final class LegacyRecord {

            /// 遷移前保存的文字
            var value: String

            /// 建立舊版持久化資料模型
            ///
            /// - Parameter value: 遷移前保存的文字
            init(value: String) {
                self.value = value
            }
        }

        /// 版本號固定為 14，低於 floor (`BuyLedgerMigrationPlan.schemas` 最舊的 V16)，讓啟動時找不到遷移路徑
        static var versionIdentifier: Schema.Version {
            Schema.Version(14, 0, 0)
        }

        /// 此 schema 唯一包含的持久化模型
        static var models: [any PersistentModel.Type] {
            [LegacyRecord.self]
        }
    }
}

// MARK: - Private Method

private extension PersistenceRecoveryTests {

    /// 建立測試專用的暫存目錄，並依序編號避免重複
    ///
    /// - Parameter name: 暫存目錄名稱
    /// - Returns: 建立的暫存目錄
    /// - Throws: 暫存目錄建立失敗時丟出錯誤
    func prepareDirectory(named name: String) throws -> URL {
        var index = 1

        while true {
            let directory = testRoot.appendingPathComponent("\(name)-\(index)", isDirectory: true)

            if FileManager.default.fileExists(atPath: directory.path) {
                index += 1
                continue
            }

            try FileManager.default.createDirectory(
                at: directory,
                withIntermediateDirectories: true
            )
            return directory
        }
    }

    /// 取得指定目錄中存在的 store 與 sidecar 檔案內容
    ///
    /// - Parameter directory: store 所在的目錄
    /// - Returns: store 檔案內容
    /// - Throws: 測試檔案讀取失敗時丟出錯誤
    func storeFiles(in directory: URL) throws -> [String: Data] {
        try FileManager.default.contentsOfDirectory(atPath: directory.path)
            .filter { $0.hasPrefix("BuyLedger.store") }
            .reduce(into: [:]) { files, name in
                files[name] = try Data(contentsOf: directory.appendingPathComponent(name))
            }
    }
}
