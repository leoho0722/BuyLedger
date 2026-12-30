//
//  BLUITestHarnessStoreResetTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import Foundation
import Testing

@testable import BuyLedger

#if DEBUG

/// `BLUITestHarness` 重設檔案資料庫的單元測試
@MainActor
struct BLUITestHarnessStoreResetTests {

    /// 驗證重設時連同 SQLite 放在旁邊的檔案一起刪除，其他檔案不受影響
    ///
    /// - Throws: 建立或讀取暫存目錄失敗時丟出錯誤
    @Test("重設時刪除資料庫與旁邊的檔案")
    func removePersistentStore_有旁邊的檔案_一起刪除() throws {
        // Given
        let directory = try TemporaryLedgerDirectory()
        let rootDirectory = directory.locations.rootDirectory
        for name in ["default.store", "default.store-shm", "default.store-wal", "other.store"] {
            try Data([1]).write(to: rootDirectory.appending(path: name))
        }

        // When
        BLUITestHarness(configuration: BLUITestConfiguration(arguments: []))
            .removePersistentStore(at: rootDirectory.appending(path: "default.store"))

        // Then
        let remaining = try FileManager.default.contentsOfDirectory(atPath: rootDirectory.path)
        #expect(remaining == ["other.store"])
        try directory.remove()
    }
}

#endif
