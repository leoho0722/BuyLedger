//
//  LegacyStoreFilesTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2027/1/2.
//

import Foundation
import Testing

@testable import BuyLedger

/// `LegacyStoreFiles` 的單元測試，在暫存目錄比對真的檔案
struct LegacyStoreFilesTests {

    // spectra-scenario: persistence-failure-recovery / One item cannot be deleted / listed names
    /// 驗證清單的每一項都找得到，名稱相近、種類不同與放在子目錄的都不算
    ///
    /// - Throws: 存取檔案失敗時丟出錯誤
    @Test("只找出清單上的檔案與目錄")
    func findItems_清單與名稱相近的檔案_只列出清單上的() throws {
        // Given
        let bench = try LaunchTestBench()
        let listedFiles = [
            "BuyLedger.store", "BuyLedger.store-wal", "BuyLedger.store-shm",
            "default.store", "default.store-wal", "default.store-shm",
            "BuyLedger-migration-state.json", "BuyLedger-migration-sequence.json",
            "BuyLedger-migration-state-unreadable-20261224T093015123Z.json",
        ]
        let listedDirectories = [
            ".BuyLedger_SUPPORT", ".default_SUPPORT", "Recovered-1", "Recovered-20",
            "MigrationBackups", "BuyLedger-shared-retired-20261224T093015123Z",
        ]
        let otherFiles = [
            "BuyLedger-launch.json", "BuyLedger.store.bak", "other.store", "Recovered-3",
            "BuyLedger-migration-state-unreadable-1.txt", "BuyLedger-shared-retired-1",
        ]
        let otherDirectories = [
            "BuyLedger-shared", "LedgerMovedAside", "Recovered-0", "Recovered-x", "Recovered-",
            "MigrationBackups-2", "com.google.firebase",
        ]
        try (listedFiles + otherFiles).forEach { try bench.addFile($0) }
        try (listedDirectories + otherDirectories).forEach { try bench.addDirectory($0) }
        try bench.addFile("LedgerMovedAside/BuyLedger.store")
        let files = LegacyStoreFiles(rootDirectory: bench.locations.rootDirectory)

        // When
        let items = try files.findItems().map(\.lastPathComponent)

        // Then
        #expect(items == (listedFiles + listedDirectories).sorted())
        #expect(files.mayExist)
        try bench.remove()
    }

    /// 驗證目錄還不存在時沒有舊檔案，列不出內容時當成有
    ///
    /// - Throws: 存取檔案失敗時丟出錯誤
    @Test("目錄不存在時沒有舊檔案，列不出內容時當成有")
    func mayExist_目錄不存在或列不出來_結果不同() throws {
        // Given
        let bench = try LaunchTestBench()
        try bench.addFile("file")
        let root = bench.locations.rootDirectory

        // When
        let results = ["absent", "file"].map {
            LegacyStoreFiles(rootDirectory: root.appending(path: $0)).mayExist
        }

        // Then
        #expect(results == [false, true])
        try bench.remove()
    }
}
