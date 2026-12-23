//
//  MigrationAssemblyTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/24.
//

import BuyLedgerShared
import ComposableArchitecture
import Foundation
import Testing

@testable import BuyLedger

/// `MigrationAssembly` 組裝出的服務的單元測試
struct MigrationAssemblyTests {

    // MARK: - Tests

    /// 驗證服務依序發布還沒匯入、匯入中與匯入完成，狀態頁的內容是兩邊相同的筆數
    ///
    /// - Throws: 建立裝置、關閉共用資料庫或刪除目錄失敗時丟出錯誤
    @Test(.timeLimit(.minutes(1)))
    func makeService_準備後要求匯入_依序發布模式並提供筆數() async throws {
        // Given
        let device = try MigrationTestDevice(
            inserting: [CategoryRecord(name: "Snacks"), MigrationTestDevice.makeOrderRecord()]
        )
        let assembly = device.makeAssembly()
        let service = assembly.makeService()
        await service.prepare()
        let reportBeforeImport = await service.report()

        // When
        var modes: [MigrationMode] = []
        service.send(.importLegacyStore)
        for await mode in service.modes() {
            modes.append(mode)
            if mode == .imported {
                break
            }
        }

        // Then
        let report = await service.report()
        let expectedCounts: [DatasetEntity: Int] = [
            .category: 1,
            .paymentMethod: 0,
            .orderSource: 0,
            .reconciliationStatus: 0,
            .feeItem: 0,
            .campaign: 0,
            .campaignReminderLink: 0,
            .order: 1,
        ]
        // 開始接收之前可能已經在匯入
        #expect([[.notImported, .importing, .imported], [.importing, .imported]].contains(modes))
        #expect(reportBeforeImport.legacyRecordCounts == expectedCounts)
        #expect(reportBeforeImport.ledger == nil)
        #expect(report.legacyRecordCounts == expectedCounts)
        #expect(report.ledger?.recordCounts == expectedCounts)
        #expect(report.ledger?.lastImportOutcome == .completed)
        try await assembly.environment.close()
        try device.remove()
    }

    /// 驗證從主執行緒要求匯入時，讀取 SwiftData 仍在背景執行
    ///
    /// - Throws: 建立裝置、關閉共用資料庫或刪除目錄失敗時丟出錯誤
    @MainActor
    @Test(.timeLimit(.minutes(1)))
    func makeService_從主執行緒要求匯入_在背景讀取() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        let isMainThread = LockIsolated<Bool?>(nil)
        let database = LegacyDatabaseSpy(device.makeDatabase()) {
            isMainThread.setValue(pthread_main_np() != 0)
        }
        let assembly = device.makeAssembly(database: database)
        let service = assembly.makeService()
        await service.prepare()

        // When
        service.send(.importLegacyStore)
        await service.prepare()

        // Then
        #expect(isMainThread.value == false)
        try await assembly.environment.close()
        try device.remove()
    }

    /// 驗證預設的讀取方式在裝置上讀得到剩餘空間
    ///
    /// - Throws: 建立裝置、關閉共用資料庫或刪除目錄失敗時丟出錯誤
    @Test
    func readAvailableCapacity_預設的讀取方式_讀得到剩餘空間() async throws {
        // Given
        let directory = try TemporaryLedgerDirectory()
        let environment = makeSharedEnvironment(configuration: directory.configuration())
        let container = TestContainerCreationLock.withLock {
            PersistenceContainer.makeInMemory(for: .testing)
        }
        let assembly = MigrationAssembly(
            environment: environment,
            locations: directory.locations,
            database: BuyLedgerDatabase(modelContainer: container, storeLocation: .inMemory),
            isLegacyStoreAvailable: true,
            storeURL: nil,
            appVersion: "2.7.0 (1)",
            now: { MigrationTestDevice.launchTime },
            makeUUID: { UUID(0) },
            recordSummary: { _ in }
        )

        // When
        let availableCapacity = assembly.readAvailableCapacity(directory.locations.rootDirectory)

        // Then
        #expect(try #require(availableCapacity) > 0)
        try await environment.close()
        try directory.remove()
    }
}
