//
//  BuyLedgerDatabaseQuarantineTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/9/26.
//

import Foundation
import Testing

@testable import BuyLedger

/// `BuyLedgerDatabase` 的單元測試，涵蓋 `quarantineStore()` 將 store 檔搬到隔離備份目錄
struct BuyLedgerDatabaseQuarantineTests {

    // MARK: - Properties

    /// 四個測試用的 store 與附屬檔案及其原始內容
    private let storeFiles = [
        "BuyLedger.store": Data([0x01, 0x02, 0x03]),
        "BuyLedger.store-wal": Data([0x04, 0x05]),
        "BuyLedger.store-shm": Data([0x06]),
        "default.store": Data([0x07, 0x08]),
    ]

    // spectra-scenario: persistence-error-contract / An in-memory database has nothing to quarantine
    /// 驗證記憶體資料庫沒有實體 store 檔可搬移，`quarantineStore()` 回傳 `nil`
    ///
    /// - Throws: 隔離失敗時丟出復原錯誤
    @Test
    func quarantineStore_記憶體資料庫_回傳空值() async throws {
        // Given
        let database = BuyLedgerDatabaseTestSupport.makeInMemoryDatabase()

        // When
        let quarantinedDirectory = try await database.quarantineStore()

        // Then
        #expect(quarantinedDirectory == nil)
    }

    /// 驗證隔離指定資料目錄時，store 與 sidecar 檔案都被移走，且位元內容保留不變
    ///
    /// - Throws: 測試檔案操作失敗時丟出檔案錯誤，隔離失敗時丟出復原錯誤，
    ///   未取得隔離目錄時由 `#require` 丟出
    @Test
    func quarantineStore_指定資料目錄_移動資料庫檔案並保留內容() async throws {
        // Given
        let directory = try makeTemporaryDirectory()
        defer {
            BuyLedgerDatabaseTestSupport.removeTemporaryDirectory(at: directory)
        }
        try writeStoreFiles(in: directory)
        let database = makeDatabase(in: directory)

        // When
        let recoveredDirectory = try await database.quarantineStore()

        // Then
        let recovered = try #require(recoveredDirectory)
        for (name, contents) in storeFiles {
            let sourceURL = directory.appendingPathComponent(name)
            let recoveredContents = try Data(contentsOf: recovered.appendingPathComponent(name))
            #expect(!FileManager.default.fileExists(atPath: sourceURL.path))
            #expect(recoveredContents == contents)
        }
    }

    /// 驗證隔離目錄的第一個序號已存在時，改用下一個序號 `Recovered-2`
    ///
    /// - Throws: 測試目錄或檔案建立失敗時丟出檔案錯誤，隔離失敗時丟出復原錯誤
    @Test
    func quarantineStore_目標序號已存在_使用下一個復原序號() async throws {
        // Given
        let directory = try makeTemporaryDirectory()
        defer {
            BuyLedgerDatabaseTestSupport.removeTemporaryDirectory(at: directory)
        }
        let existingDirectory = directory.appendingPathComponent("Recovered-1", isDirectory: true)
        try FileManager.default.createDirectory(
            at: existingDirectory,
            withIntermediateDirectories: false
        )
        try writeStoreFiles(in: directory)
        let database = makeDatabase(in: directory)

        // When
        let recoveredDirectory = try await database.quarantineStore()

        // Then
        #expect(recoveredDirectory?.lastPathComponent == "Recovered-2")
    }

    // spectra-scenario: persistence-error-contract / No store files require no recovery directory
    /// 驗證來源沒有 store 檔案時回傳 `nil`，且不建立隔離目錄
    ///
    /// - Throws: 測試目錄建立或讀取失敗時丟出檔案錯誤，隔離失敗時丟出復原錯誤
    @Test
    func quarantineStore_沒有資料庫檔案_回傳空值且不建立目錄() async throws {
        // Given
        let directory = try makeTemporaryDirectory()
        defer {
            BuyLedgerDatabaseTestSupport.removeTemporaryDirectory(at: directory)
        }
        let database = makeDatabase(in: directory)

        // When
        let recoveredDirectory = try await database.quarantineStore()

        // Then
        let directoryContents = try FileManager.default.contentsOfDirectory(atPath: directory.path)
        #expect(recoveredDirectory == nil)
        #expect(directoryContents == [])
    }

    // spectra-scenario: persistence-error-contract / Raw framework errors stop at the persistence boundary
    /// 驗證 store 目錄不可寫入時，建立隔離備份目錄會回報復原錯誤與底層權限錯誤
    ///
    /// - Throws: 測試檔案或權限設定失敗時丟出檔案錯誤，未取得原始權限或預期錯誤時由 `#require` 丟出
    @Test
    func quarantineStore_建立備份目錄失敗_回報復原錯誤() async throws {
        // Given
        let directory = try makeTemporaryDirectory()
        defer {
            BuyLedgerDatabaseTestSupport.removeTemporaryDirectory(at: directory)
        }
        try writeStoreFiles(in: directory)
        let database = makeDatabase(in: directory)
        let fileManager = FileManager.default
        let attributes = try fileManager.attributesOfItem(atPath: directory.path)
        let originalPermissions = try #require(attributes[.posixPermissions] as? NSNumber).intValue
        defer {
            do {
                try fileManager.setAttributes(
                    [.posixPermissions: originalPermissions],
                    ofItemAtPath: directory.path
                )
            } catch {
                Issue.record("無法還原測試暫存目錄權限：\(error.localizedDescription)")
            }
        }
        try fileManager.setAttributes(
            [.posixPermissions: originalPermissions & ~0o222],
            ofItemAtPath: directory.path
        )
        var actualError: PersistenceRecoveryError?

        // When
        do {
            _ = try await database.quarantineStore()
        } catch {
            actualError = error
        }

        // Then
        let error = try #require(actualError)
        let actualUnderlying: (any Error & Sendable)?
        switch error {
        case .directoryCreationFailed(let underlying):
            actualUnderlying = underlying

        case .directoryResolutionFailed, .fileMoveFailed:
            actualUnderlying = nil
        }
        let cocoaError = try #require(actualUnderlying) as NSError
        #expect(cocoaError.domain == NSCocoaErrorDomain)
        #expect(cocoaError.code == NSFileWriteNoPermissionError)
    }

    // spectra-scenario: persistence-error-contract / Raw framework errors stop at the persistence boundary / Foundation save error
    // spectra-scenario: persistence-error-contract / A file move failure identifies the file
    // spectra-scenario: persistence-error-contract / A file move failure identifies the file / Store sidecar cannot move
    /// 驗證 `BuyLedger.store-wal` 被鎖定無法搬移時，錯誤指出該 sidecar 檔名與底層權限錯誤，已經搬走的檔案搬回原位
    ///
    /// - Throws: 測試檔案建立或鎖定設定失敗時丟出檔案錯誤，未取得預期錯誤時由 `#require` 丟出
    @Test
    func quarantineStore_移動資料庫檔案失敗_回報檔名與底層錯誤() async throws {
        // Given
        let directory = try makeTemporaryDirectory()
        defer {
            BuyLedgerDatabaseTestSupport.removeTemporaryDirectory(at: directory)
        }
        try writeStoreFiles(in: directory)
        let database = makeDatabase(in: directory)
        let fileManager = FileManager.default
        let sidecarURL = directory.appendingPathComponent("BuyLedger.store-wal")
        try fileManager.setAttributes([.immutable: true], ofItemAtPath: sidecarURL.path)
        defer {
            do {
                try fileManager.setAttributes([.immutable: false], ofItemAtPath: sidecarURL.path)
            } catch {
                Issue.record("無法解除測試 sidecar 鎖定：\(error.localizedDescription)")
            }
        }
        var actualError: PersistenceRecoveryError?

        // When
        do {
            _ = try await database.quarantineStore()
        } catch {
            actualError = error
        }

        // Then
        let error = try #require(actualError)
        let actualFileName: String?
        let actualUnderlying: (any Error & Sendable)?
        switch error {
        case .fileMoveFailed(let fileName, let underlying):
            actualFileName = fileName
            actualUnderlying = underlying

        case .directoryResolutionFailed, .directoryCreationFailed:
            actualFileName = nil
            actualUnderlying = nil
        }
        let fileName = try #require(actualFileName)
        #expect(fileName == "BuyLedger.store-wal")
        let cocoaError = try #require(actualUnderlying) as NSError
        #expect(cocoaError.domain == NSCocoaErrorDomain)
        #expect(cocoaError.code == NSFileWriteNoPermissionError)
        let directoryContents = try fileManager.contentsOfDirectory(atPath: directory.path)
        #expect(Set(directoryContents) == Set(storeFiles.keys))
        for (name, contents) in storeFiles {
            #expect(try Data(contentsOf: directory.appendingPathComponent(name)) == contents)
        }
    }

    // spectra-scenario: persistence-error-contract / Application Support resolution failure is classified as recovery failure
    // spectra-scenario: persistence-error-contract / Application Support resolution failure is classified as recovery failure / Application Support lookup fails
    // spectra-scenario: persistence-error-contract / Raw framework errors stop at the persistence boundary
    /// 驗證 Application Support 目錄解析失敗時，丟出 `.directoryResolutionFailed`，且保留底層錯誤的網域與代碼
    ///
    /// - Throws: 沒有捕捉到錯誤時由 `#require` 丟出測試斷言錯誤
    @Test
    func quarantineStore_ApplicationSupport解析失敗_保留底層錯誤() async throws {
        // Given
        let modelContainer = TestContainerCreationLock.withLock {
            PersistenceContainer.InMemory(context: .testing).makeContainer()
        }
        let database = BuyLedgerDatabase(
            modelContainer: modelContainer,
            resolveStoreDirectory: {
                throw NSError(domain: NSCocoaErrorDomain, code: NSFileNoSuchFileError)
            }
        )
        var actualError: PersistenceRecoveryError?

        // When
        do {
            _ = try await database.quarantineStore()
        } catch {
            actualError = error
        }

        // Then
        let error = try #require(actualError)
        let actualUnderlying: (any Error & Sendable)?
        switch error {
        case .directoryResolutionFailed(let underlying):
            actualUnderlying = underlying

        case .directoryCreationFailed, .fileMoveFailed:
            actualUnderlying = nil
        }
        let cocoaError = try #require(actualUnderlying) as NSError
        #expect(cocoaError.domain == NSCocoaErrorDomain)
        #expect(cocoaError.code == NSFileNoSuchFileError)
    }
}

// MARK: - Private Method

private extension BuyLedgerDatabaseQuarantineTests {

    /// 建立隔離測試獨用的暫存目錄
    ///
    /// - Returns: 已建立的空目錄
    /// - Throws: 目錄建立失敗時丟出底層檔案錯誤
    func makeTemporaryDirectory() throws -> URL {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("BuyLedgerQuarantine-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: false)
        return directory
    }

    /// 將 store 與附屬檔案寫入指定的測試目錄
    ///
    /// - Parameter directory: 要寫入測試檔案的目錄
    /// - Throws: 檔案寫入失敗時丟出底層檔案錯誤
    func writeStoreFiles(in directory: URL) throws {
        for (name, contents) in storeFiles {
            try contents.write(to: directory.appendingPathComponent(name))
        }
    }

    /// 建立透過指定位置隔離測試檔案的資料庫，使用記憶體容器避免 SQLite 改寫測試檔案
    ///
    /// - Parameter directory: `quarantineStore()` 要檢查的目錄
    /// - Returns: 使用指定 store 目錄的資料庫
    func makeDatabase(in directory: URL) -> BuyLedgerDatabase {
        let modelContainer = TestContainerCreationLock.withLock {
            PersistenceContainer.InMemory(context: .testing).makeContainer()
        }
        return BuyLedgerDatabase(
            modelContainer: modelContainer,
            resolveStoreDirectory: { directory }
        )
    }
}
