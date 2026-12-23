//
//  MigrationReporterTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/24.
//

import Testing

@testable import BuyLedger

/// `MigrationReporter` 的單元測試，使用真正的共用資料庫檔案
struct MigrationReporterTests {

    // spectra-scenario: migration-diagnostics / The shared database cannot be read
    /// 驗證共用資料庫的檔案打不開時，回報打不開，不說成還沒有建立
    ///
    /// - Throws: 建立裝置、損壞檔案或刪除目錄失敗時丟出錯誤
    @Test
    func makeReport_共用資料庫打不開_回報打不開() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        try device.damageSharedDatabase()
        let operations = device.makeAssembly().makeOperations()
        let reporter = MigrationReporter(
            database: device.makeDatabase(),
            ledger: operations.ledger
        )

        // When
        let report = await reporter.makeReport()

        // Then
        #expect(report.ledger == .unopenable)
        #expect(report.legacyRecordCounts?[.order] == 1)
        try await operations.terminate()
        try device.remove()
    }

    /// 驗證共用資料庫打得開但讀不出遷移狀態時，回報讀不出來
    ///
    /// - Throws: 建立裝置、修改共用資料庫或刪除目錄失敗時丟出錯誤
    @Test
    func makeReport_讀不出遷移狀態_回報讀不出來() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        let launch = await device.launch(device.makeAssembly())
        #expect(await launch.operations.perform(.importLegacyStore) == .imported)
        try await launch.operations.terminate()
        try device.makeSharedStatusUnreadable()
        let operations = device.makeAssembly().makeOperations()
        let reporter = MigrationReporter(
            database: device.makeDatabase(),
            ledger: operations.ledger
        )

        // When
        let report = await reporter.makeReport()

        // Then
        #expect(report.ledger == .unreadable)
        try await operations.terminate()
        try device.remove()
    }
}
