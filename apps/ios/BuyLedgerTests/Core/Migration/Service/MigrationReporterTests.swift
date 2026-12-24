//
//  MigrationReporterTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/24.
//

import BuyLedgerShared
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
        try await device.launch(device.makeAssembly()).terminate()
        try device.damageSharedDatabase()
        let operations = device.makeAssembly().makeOperations()

        // When
        let report = await operations.reporter.makeReport()

        // Then
        #expect(report.ledger == .unopenable)
        #expect(report.legacyRecordCounts?[.order] == 1)
        try await operations.ledger.environment.object.close()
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
        #expect(await launch.perform(.importLegacyStore) == .imported)
        try await launch.terminate()
        try device.makeSharedStatusUnreadable()
        let operations = device.makeAssembly().makeOperations()

        // When
        let report = await operations.reporter.makeReport()

        // Then
        #expect(report.ledger == .unreadable)
        try await operations.ledger.environment.object.close()
        try device.remove()
    }

    /// 驗證 SwiftData 打不開時不回報筆數，不把替代的空資料庫說成沒有資料
    ///
    /// - Throws: 建立裝置或刪除目錄失敗時丟出錯誤
    @Test
    func makeReport_SwiftData打不開_不回報筆數() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        let operations = device.makeAssembly(isLegacyStoreAvailable: false).makeOperations()

        // When
        let report = await operations.reporter.makeReport()

        // Then
        #expect(report.legacyRecordCounts == nil)
        try await operations.ledger.environment.object.close()
        try device.remove()
    }
}
