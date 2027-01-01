//
//  LegacyStoreFileTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/24.
//

import Foundation
import Testing

@testable import BuyLedger

/// `LegacyStoreFile` 空間檢查的單元測試
struct LegacyStoreFileTests {

    // spectra-scenario: legacy-store-import / Not enough free space
    /// 驗證剩餘空間至少要有資料庫檔案與 `-wal` 合計的兩倍，讀不到剩餘空間時視為不足
    ///
    /// - Parameters:
    ///   - availableCapacity: 裝置剩下的空間
    ///   - expected: 空間是否足夠
    /// - Throws: 建立檔案或刪除目錄失敗時丟出錯誤
    @Test(arguments: [
        (500_000_000, false),
        (599_999_999, false),
        (600_000_000, true),
        (nil, false),
    ] as [(Int64?, Bool)])
    func requiredByteCountForImport_資料庫與WAL共300MB_至少要有兩倍(
        availableCapacity: Int64?,
        expected: Bool
    ) throws {
        // Given
        let directory = try TemporaryLedgerDirectory()
        let url = directory.locations.rootDirectory.appending(path: "BuyLedger.store")
        try makeFile(at: url, byteCount: 280_000_000)
        try makeFile(at: URL(filePath: url.path + "-wal"), byteCount: 20_000_000)
        let storeFile = LegacyStoreFile(
            url: url,
            backup: MigrationColdBackup(
                storeURL: url,
                directory: directory.locations.backupsDirectory,
                now: { MigrationTestValues().launchTime }
            ),
            readAvailableCapacity: { _ in availableCapacity }
        )

        // When
        let requiredByteCount = storeFile.requiredByteCountForImport

        // Then
        #expect(requiredByteCount == 600_000_000)
        #expect(storeFile.hasSpace(for: requiredByteCount) == expected)
        try directory.remove()
    }
}

// MARK: - Private Method

private extension LegacyStoreFileTests {

    /// 建立指定大小、沒有實際內容的檔案，幾乎不佔空間
    ///
    /// - Parameters:
    ///   - url: 檔案的位置
    ///   - byteCount: 檔案的大小
    /// - Throws: 建立檔案失敗時丟出錯誤
    func makeFile(at url: URL, byteCount: UInt64) throws {
        try Data().write(to: url)
        let handle = try FileHandle(forWritingTo: url)
        try handle.truncate(atOffset: byteCount)
        try handle.close()
    }
}
