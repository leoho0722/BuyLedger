//
//  MigrationAssemblyTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/24.
//

import BuyLedgerShared
import Foundation
import Testing

@testable import BuyLedger

/// `MigrationAssembly` 組裝出的服務的單元測試
struct MigrationAssemblyTests {

    /// 驗證服務由還沒匯入、進行中到發布已經切換，狀態頁的內容是兩邊相同的筆數
    ///
    /// - Throws: 建立裝置、關閉共用資料庫或刪除目錄失敗時丟出錯誤
    @Test(.timeLimit(.hangLimit))
    func makeRuntime_第一次啟動_切換後發布模式並提供筆數() async throws {
        // Given
        let device = try MigrationTestDevice(
            inserting: [CategoryRecord(name: "Snacks"), MigrationTestDevice.makeOrderRecord()]
        )
        let assembly = device.makeAssembly()
        let service = assembly.makeRuntime().service

        // When
        let statuses = service.statuses()
        await service.finishPreparing()
        var modes: [MigrationMode] = []
        for await status in statuses {
            modes.append(status.mode)
            if status.mode == .sharedPrimary {
                break
            }
        }
        let report = try #require(await service.refreshStatus().report)

        // Then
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
        #expect(modes.first == .notImported)
        #expect(modes.dropLast().allSatisfy { [.notImported, .importing].contains($0) })
        #expect(modes.last == .sharedPrimary)
        #expect(report.legacyRecordCounts == expectedCounts)
        #expect(report.ledger.status?.recordCounts == expectedCounts)
        #expect(report.ledger.status?.lastImportOutcome == .completed)
        try await assembly.environment.close()
        try device.remove()
    }

    /// 驗證從主執行緒開始準備時，讀取 SwiftData 仍在背景執行
    ///
    /// - Throws: 建立裝置、關閉共用資料庫或刪除目錄失敗時丟出錯誤
    @Test(.timeLimit(.hangLimit))
    @MainActor
    func makeRuntime_從主執行緒開始準備_在背景讀取() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        let isMainThread = LockedValue<Bool?>(nil)
        let database = LegacyDatabaseSpy(device.makeDatabase(), afterRead: 1) {
            isMainThread.setValue(pthread_main_np() != 0)
        }
        let assembly = device.makeAssembly(database: database)
        let service = assembly.makeRuntime().service

        // When
        await service.finishPreparing()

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
        let environment = SharedLedgerTestSupport.makeEnvironment(in: directory)
        let container = TestContainerCreationLock.withLock {
            PersistenceContainer.InMemory(context: .testing).makeContainer()
        }
        let assembly = MigrationAssembly(
            environment: environment,
            locations: directory.locations,
            legacyStore: LegacyStore(debugFileURL: nil) {
                LegacyStore.Opening(
                    database: BuyLedgerDatabase(
                        modelContainer: container,
                        resolveStoreDirectory: nil
                    ),
                    isAvailable: true
                )
            },
            appVersion: MigrationTestDevice.appVersion,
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
