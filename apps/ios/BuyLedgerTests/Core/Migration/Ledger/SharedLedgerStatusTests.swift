//
//  SharedLedgerStatusTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/24.
//

import SQLite3
import Testing

@testable import BuyLedger

/// `SharedLedgerStatus` 由共用模組的狀態轉換的單元測試
struct SharedLedgerStatusTests {

    /// 驗證切換與寫回的時間各自對應到自己的欄位
    ///
    /// - Throws: 建立裝置、寫入共用資料庫或刪除目錄失敗時丟出錯誤
    @Test
    func init_記錄過切換與寫回_時間對應到各自的欄位() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        let firstLaunch = await device.launch(device.makeAssembly())
        #expect(await firstLaunch.operations.perform(.importLegacyStore) == .imported)
        try await firstLaunch.operations.terminate()
        _ = try SQLiteTestDatabase.firstColumnValues(
            of: """
                INSERT INTO MigrationMeta(key, value)
                VALUES ('primarySwitchedAt', '2000'), ('landedAt', '3000')
                """,
            at: device.sharedDatabaseURL,
            flags: SQLITE_OPEN_READWRITE
        )

        // When
        let launch = await device.launch(device.makeAssembly())

        // Then
        let status = try #require(await launch.operations.ledger.status())
        #expect(status.switchedAt == EpochMilliseconds(2_000))
        #expect(status.landedAt == EpochMilliseconds(3_000))
        try await launch.operations.terminate()
        try device.remove()
    }
}
