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
        #expect(await firstLaunch.perform(.importLegacyStore) == .imported)
        try await firstLaunch.terminate()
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
        try await launch.terminate()
        try device.remove()
    }

    /// 驗證最近一次寫回的時間、三種筆數與備份各自對應到自己的欄位
    ///
    /// - Throws: 建立裝置、寫入共用資料庫或刪除目錄失敗時丟出錯誤
    @Test
    func init_記錄過寫回的結果_內容對應到各自的欄位() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        try await device.launchAfterImport().terminate()
        try device.setSharedMeta("alignmentCount", to: "4")
        try device.setSharedMeta("alignmentLastAt", to: "5000")
        try device.setSharedMeta(
            "alignmentLastResult",
            to: #"{"inserted":1,"updated":2,"removed":3,"backupName":"landing-1"}"#
        )

        // When
        let launch = await device.launch(device.makeAssembly())

        // Then
        #expect(
            try await launch.sharedStatus().lastAlignment == SharedLedgerStatus.Alignment(
                completedAt: EpochMilliseconds(5_000),
                counts: ReverseAlignment.Counts(insertedCount: 1, updatedCount: 2, removedCount: 3),
                backupName: "landing-1"
            )
        )
        try await launch.terminate()
        try device.remove()
    }

    /// 驗證還沒完成的對齊與照片找不到的訂單各自對應到自己的欄位
    ///
    /// - Throws: 建立裝置、寫入共用資料庫或刪除目錄失敗時丟出錯誤
    @Test
    func init_記錄過切換後的對齊_內容對應到各自的欄位() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        try await device.launchAfterImport().terminate()
        try device.setSharedMeta("alignmentBackupName", to: "alignment-1")
        try device.setSharedMeta("ordersMissingPhotos", to: #"["A1","A2"]"#)

        // When
        let launch = await device.launch(device.makeAssembly())

        // Then
        let status = try await launch.sharedStatus()
        #expect(status.alignmentBackupName == "alignment-1")
        #expect(status.orderIDsMissingPhotos == ["A1", "A2"])
        try await launch.terminate()
        try device.remove()
    }
}
