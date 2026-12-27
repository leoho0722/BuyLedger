//
//  MigrationReporterTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/24.
//

import BuyLedgerShared
import Foundation
import Testing

@testable import BuyLedger

/// `MigrationReporter` 的單元測試，使用真正的共用資料庫檔案
struct MigrationReporterTests {

    // spectra-scenario: migration-diagnostics / The shared database cannot be read before the switch
    /// 驗證還沒切換而共用資料庫的檔案打不開時，回報打不開，不說成還沒有建立
    ///
    /// - Throws: 建立裝置、損壞檔案或刪除目錄失敗時丟出錯誤
    @Test
    func makeReport_共用資料庫打不開_回報打不開() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        try await device.importLegacyStore()
        try device.damageSharedDatabase()
        let operations = device.makeAssembly().makeOperations()
        operations.reporter.legacyStore.open()

        // When
        let report = await operations.reporter.makeReport()

        // Then
        #expect(report.ledger == .unopenable)
        #expect(report.legacyRecordCounts?[.order] == 1)
        #expect(report.switchedAt == nil)
        #expect(report.retirement == nil)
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
        try await device.importLegacyStore()
        try device.makeSharedStatusUnreadable()
        let operations = device.makeAssembly().makeOperations()

        // When
        let report = await operations.reporter.makeReport()

        // Then
        #expect(report.ledger == .unreadable)
        try await operations.ledger.environment.object.close()
        try device.remove()
    }

    /// 驗證這次啟動沒有開啟 SwiftData 時，不為了計算筆數而開啟它
    ///
    /// - Throws: 建立裝置或刪除目錄失敗時丟出錯誤
    @Test
    func makeReport_SwiftData沒有開啟_不開啟也不回報筆數() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        let operations = device.makeAssembly().makeOperations()

        // When
        let report = await operations.reporter.makeReport()

        // Then
        #expect(report.legacyRecordCounts == nil)
        #expect(device.legacyStoreOpenings == [0])
        try await operations.ledger.environment.object.close()
        try device.remove()
    }

    // spectra-scenario: migration-diagnostics / After the retirement
    /// 驗證切換並退役之後，回報狀態檔記錄的切換與退役時間，以及匯入當時的筆數
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test
    func makeReport_切換並退役之後_回報兩個時間與匯入時的筆數() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        try await device.launch().terminate()
        let operations = device.makeAssembly(at: MigrationTestDevice.nextDayTime).makeOperations()
        try #require(await operations.ledger.open().status != nil)

        // When
        let report = await operations.reporter.makeReport()

        // Then
        let switchedAt = EpochMilliseconds(MigrationTestDevice.switchTime)
        #expect(report.switchedAt == switchedAt)
        #expect(
            report.retirement
                == LegacyStoreRetirement(stoppedAt: switchedAt, dataThrough: switchedAt)
        )
        #expect(report.ledger.status?.importedRecordCounts?[.order] == 1)
        #expect(report.legacyRecordCounts == nil)
        #expect(device.legacyStoreOpenings.last == 0)
        try await operations.ledger.environment.object.close()
        try device.remove()
    }

    /// 驗證列出移開保留的共用資料庫，越晚移開的越前面，看不出時間的放在最後，其他目錄不算
    ///
    /// - Throws: 建立裝置、建立目錄或刪除目錄失敗時丟出錯誤
    @Test
    func makeReport_有移開保留的共用資料庫_由新到舊列出() async throws {
        // Given
        let device = try MigrationTestDevice()
        let prefix = device.locations.movedAsideDirectoryPrefix
        let names = [
            "\(prefix)unknown",
            "\(prefix)20261224T093015123Z",
            "\(prefix)20261225T093015123Z",
            "MigrationBackups",
        ]
        for name in names {
            try FileManager.default.createDirectory(
                at: device.locations.rootDirectory.appending(path: name),
                withIntermediateDirectories: true
            )
        }
        let operations = device.makeAssembly().makeOperations()

        // When
        let report = await operations.reporter.makeReport()

        // Then
        #expect(
            report.movedAsideLedgers == [
                MovedAsideLedger(movedAt: EpochMilliseconds(MigrationTestDevice.nextDayTime)),
                MovedAsideLedger(movedAt: EpochMilliseconds(MigrationTestDevice.launchTime)),
                MovedAsideLedger(movedAt: nil),
            ]
        )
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
        operations.reporter.legacyStore.open()

        // When
        let report = await operations.reporter.makeReport()

        // Then
        #expect(report.legacyRecordCounts == nil)
        try await operations.ledger.environment.object.close()
        try device.remove()
    }
}
