//
//  BLUITestHarnessMigrationTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/24.
//

import BuyLedgerShared
import ComposableArchitecture
import Foundation
import Testing

@testable import BuyLedger

#if DEBUG

/// `BLUITestHarness` 決定資料遷移要不要匯入的單元測試
@MainActor
struct BLUITestHarnessMigrationTests {

    // spectra-scenario: ui-test-launch-harness / A default UI test launch does not import
    /// 驗證預設的 UI 測試啟動只交給引擎準備、處理阻擋畫面與讀取內容，不匯入也不比對
    @Test
    func applyMigrationPolicy_預設啟動_不匯入也不比對() {
        // Given
        let requests = LockIsolated<[MigrationRequest]>([])
        let configuration = BLUITestConfiguration(arguments: ["-BLUITest"])
        let resolution = MigrationRequest.resolveBlock(.retry, reason: .stateFileUnavailable)

        // When
        let service = BLUITestHarness.applyMigrationPolicy(
            to: makeService(recording: requests),
            configuration: configuration
        )
        for request in [
            .prepareLedger, resolution, .importLegacyStore, .compareStoresDaily,
            .compareStores, .checkFormulas, .recheck, .refreshReport,
        ] as [MigrationRequest] {
            service.send(request)
        }

        // Then
        #expect(requests.value == [.prepareLedger, resolution, .refreshReport])
    }

    // spectra-scenario: ui-test-launch-harness / A default UI test launch does not import
    /// 驗證預設的 UI 測試啟動準備完畢並收到匯入要求之後，裝置上沒有共用資料庫
    ///
    /// - Throws: 建立裝置、關閉共用資料庫或刪除目錄失敗時丟出錯誤
    @Test(.timeLimit(.minutes(1)))
    func applyMigrationPolicy_預設啟動_不建立共用資料庫() async throws {
        // Given
        let device = try MigrationTestDevice(
            inserting: [MigrationTestDevice.makeOrderRecord()],
            isStoredInMemoryOnly: true
        )
        let assembly = device.makeAssembly()
        let service = BLUITestHarness.applyMigrationPolicy(
            to: assembly.makeRuntime().service,
            configuration: BLUITestConfiguration(arguments: ["-BLUITest"])
        )

        // When
        await service.finishPreparing()
        service.send(.importLegacyStore)
        await service.waitUntilIdle()

        // Then
        #expect(await service.currentStatus().gate == .ready)
        #expect(!FileManager.default.fileExists(atPath: device.sharedDatabaseURL.path))
        try await assembly.environment.close()
        try device.remove()
    }

    /// 驗證不是 UI 測試啟動時，匯入照常交給引擎
    @Test
    func applyMigrationPolicy_不是UI測試_匯入照常執行() {
        // Given
        let requests = LockIsolated<[MigrationRequest]>([])
        let configuration = BLUITestConfiguration(arguments: ["-BLUITestMigration", "disabled"])

        // When
        let service = BLUITestHarness.applyMigrationPolicy(
            to: makeService(recording: requests),
            configuration: configuration
        )
        service.send(.importLegacyStore)

        // Then
        #expect(requests.value == [.importLegacyStore])
    }

    // spectra-scenario: ui-test-launch-harness / A migration UI test launch
    /// 驗證要求完成匯入的啟動在準備結束時已經匯入並比對過，之後同一天不再比對
    ///
    /// - Throws: 建立裝置、關閉共用資料庫或刪除目錄失敗時丟出錯誤
    @Test(.timeLimit(.minutes(1)))
    func applyMigrationPolicy_要求完成匯入_準備結束時已匯入() async throws {
        // Given
        let device = try MigrationTestDevice(
            inserting: [MigrationTestDevice.makeOrderRecord()],
            isStoredInMemoryOnly: true
        )
        let assembly = device.makeAssembly()
        let configuration = BLUITestConfiguration(
            arguments: ["-BLUITest", "-BLUITestMigration", "completed"]
        )
        let service = BLUITestHarness.applyMigrationPolicy(
            to: assembly.makeRuntime().service,
            configuration: configuration
        )

        // When
        await service.finishPreparing()

        // Then
        let status = await service.currentStatus()
        let report = try #require(status.report)
        #expect(status.mode == .imported)
        #expect(report.ledger.status?.recordCounts[.order] == 1)
        #expect(report.legacyRecordCounts?[.order] == 1)
        #expect(report.ledger.status?.shadow.lastCheckOutcome == .matched)
        service.send(.compareStoresDaily)
        await service.waitUntilIdle()
        #expect(await service.currentStatus() == status)
        try await assembly.environment.close()
        try device.remove()
    }
}

// MARK: - Private Method

private extension BLUITestHarnessMigrationTests {

    /// 建立只記錄送出工作的服務
    ///
    /// - Parameter requests: 記下送出的工作
    /// - Returns: 遷移服務
    func makeService(recording requests: LockIsolated<[MigrationRequest]>) -> MigrationService {
        var service = MigrationService.previewValue
        service.send = { request in
            requests.withValue {
                $0.append(request)
            }
        }
        return service
    }
}

#endif
