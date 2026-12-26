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

    /// 驗證服務依序發布還沒匯入、匯入中與匯入完成，狀態頁的內容是兩邊相同的筆數
    ///
    /// - Throws: 建立裝置、關閉共用資料庫或刪除目錄失敗時丟出錯誤
    @Test(.timeLimit(.minutes(1)))
    func makeRuntime_準備後要求匯入_依序發布模式並提供筆數() async throws {
        // Given
        let device = try MigrationTestDevice(
            inserting: [CategoryRecord(name: "Snacks"), MigrationTestDevice.makeOrderRecord()]
        )
        let assembly = device.makeAssembly()
        let service = assembly.makeRuntime().service
        await service.finishPreparing()
        let reportBeforeImport = try #require(await service.refreshedStatus().report)

        // When
        var modes: [MigrationMode] = []
        service.send(.importLegacyStore)
        for await status in service.statuses() {
            modes.append(status.mode)
            if status.mode == .imported {
                break
            }
        }

        // Then
        let report = try #require(await service.currentStatus().report)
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
        #expect(reportBeforeImport.ledger == .missing)
        #expect(report.legacyRecordCounts == expectedCounts)
        #expect(report.ledger.status?.recordCounts == expectedCounts)
        #expect(report.ledger.status?.lastImportOutcome == .completed)
        try await assembly.environment.close()
        try device.remove()
    }

    /// 驗證重做的寫入結果不同時不用另外要求就比對，記下寫入的名稱並重建共用資料庫
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test(.timeLimit(.minutes(1)))
    func makeRuntime_重做的結果不同_自動比對並重建() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        let assembly = device.makeAssembly()
        let runtime = assembly.makeRuntime()
        await runtime.service.finishPreparing()
        runtime.service.send(.importLegacyStore)
        await runtime.service.waitUntilIdle()
        // 只有共用資料庫已經有這筆訂單，同一個編號的新增會被拒絕
        try await AlignmentTestSupport.saveSharedOrders(
            [.fixture(id: "A0002")],
            in: runtime.mirroring.environment
        )
        let orders = OrderMirror(
            database: device.makeDatabase(),
            mirroring: runtime.mirroring,
            makeUUID: { UUID() }
        )

        // When
        try await orders.service.createOrder(.fixture(id: "A0002", notes: "只在 SwiftData"))
        await runtime.service.waitUntilIdle()

        // Then
        let status = try #require(await runtime.service.refreshedStatus().report?.ledger.status)
        #expect(runtime.mirroring.coordinator.permission == .shadow)
        #expect(status.shadow.checkCount == 1)
        #expect(status.shadow.mismatchCount == 1)
        #expect(status.issues.first?.code == "shadowResultMismatch")
        #expect(status.issues.first?.detail.hasPrefix("createOrder ") == true)
        #expect(device.summaries.count == 2)
        try await assembly.environment.close()
        try device.remove()
    }

    /// 驗證從主執行緒要求匯入時，讀取 SwiftData 仍在背景執行
    ///
    /// - Throws: 建立裝置、關閉共用資料庫或刪除目錄失敗時丟出錯誤
    @MainActor
    @Test(.timeLimit(.minutes(1)))
    func makeRuntime_從主執行緒要求匯入_在背景讀取() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        let isMainThread = LockIsolated<Bool?>(nil)
        let database = LegacyDatabaseSpy(device.makeDatabase()) {
            isMainThread.setValue(pthread_main_np() != 0)
        }
        let assembly = device.makeAssembly(database: database)
        let service = assembly.makeRuntime().service
        await service.finishPreparing()

        // When
        service.send(.importLegacyStore)
        await service.waitUntilIdle()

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
            buildPrimaryStore: .swiftData,
            environment: environment,
            locations: directory.locations,
            database: BuyLedgerDatabase(modelContainer: container, storeLocation: .inMemory),
            legacyStore: .inMemory,
            appVersion: "2.7.0 (1)",
            calendar: TestEnvironment.fixedCalendar(),
            now: { MigrationTestDevice.launchTime },
            makeUUID: { UUID(0) },
            monthlyFormulaProbe: DashboardFormulaProbe(monthlyGoal: 0).probe,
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
