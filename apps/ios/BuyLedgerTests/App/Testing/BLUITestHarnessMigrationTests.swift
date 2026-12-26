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

/// `BLUITestHarness` 決定資料遷移要做到哪裡的單元測試
@MainActor
struct BLUITestHarnessMigrationTests {

    /// 驗證只有 UI 測試的啟動會在主內容出現之前送出匯入與比對
    ///
    /// - Parameters:
    ///   - arguments: App 啟動參數
    ///   - expected: 預期送出的工作
    @Test(
        "只有 UI 測試的啟動先匯入並比對",
        arguments: [
            ([], []),
            (["-BLUITestMigration", "switched"], []),
            (["-BLUITest"], [.importLegacyStore, .compareStoresDaily]),
        ] as [([String], [MigrationRequest])]
    )
    func applyMigrationPolicy_各種啟動_只有UI測試先匯入並比對(
        arguments: [String],
        expected: [MigrationRequest]
    ) async {
        // Given
        let requests = LockIsolated<[MigrationRequest]>([])
        let service = BLUITestHarness.applyMigrationPolicy(
            to: makeService(recording: requests),
            configuration: BLUITestConfiguration(arguments: arguments)
        )

        // When
        let gate = await service.finishPreparing()

        // Then
        #expect(gate == .ready)
        #expect(requests.value == expected)
    }

    /// 驗證只有要求切換中止的 UI 測試回報沒有可用空間，其他啟動沿用正式的讀取
    ///
    /// - Parameters:
    ///   - arguments: App 啟動參數
    ///   - expected: 預期讀到的空間
    @Test(
        "只有要求切換中止的 UI 測試回報沒有空間",
        arguments: [
            ([], 512),
            (["-BLUITestMigration", "notSwitched"], 512),
            (["-BLUITest"], 512),
            (["-BLUITest", "-BLUITestMigration", "notSwitched"], 0),
        ] as [([String], Int64)]
    )
    func availableCapacityReader_各種啟動_只有要求切換中止時回報沒有空間(
        arguments: [String],
        expected: Int64
    ) {
        // Given
        let configuration = BLUITestConfiguration(arguments: arguments)

        // When
        let readAvailableCapacity = BLUITestHarness.availableCapacityReader(
            replacing: { _ in 512 },
            configuration: configuration
        )

        // Then
        #expect(readAvailableCapacity(.temporaryDirectory) == expected)
    }

    // spectra-scenario: ui-test-launch-harness / A test that needs an aborted switch
    /// 驗證要求切換中止的啟動經正式的空間檢查而阻擋，沒有匯入也沒有切換，狀態頁帶出相同的原因
    ///
    /// - Throws: 建立裝置、關閉共用資料庫或刪除目錄失敗時丟出錯誤
    @Test("要求切換中止的啟動因為空間不足而阻擋", .timeLimit(.minutes(1)))
    func prepare_要求切換中止_因為空間不足而阻擋() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        let configuration = BLUITestConfiguration(
            arguments: ["-BLUITest", "-BLUITestMigration", "notSwitched"]
        )
        var assembly = device.makeAssembly(buildPrimaryStore: .shared)
        assembly.readAvailableCapacity = BLUITestHarness.availableCapacityReader(
            replacing: assembly.readAvailableCapacity,
            configuration: configuration
        )
        let service = BLUITestHarness.applyMigrationPolicy(
            to: assembly.makeRuntime().service,
            configuration: configuration
        )

        // When
        let gate = await service.finishPreparing()
        let status = await service.refreshedStatus()
        var blockReason: LaunchBlockReason?
        if case .blocked(let block) = gate {
            blockReason = block.reason
        }

        // Then
        #expect(blockReason == .switchAborted(.insufficientSpace))
        #expect(status.gate == gate)
        #expect(status.mode == .needsAttention(.insufficientSpace))
        #expect(device.state?.primaryStore == .swiftData)
        #expect(!FileManager.default.fileExists(atPath: device.sharedDatabaseURL.path))
        try await assembly.environment.close()
        try device.remove()
    }
}

// MARK: - Private Method

private extension BLUITestHarnessMigrationTests {

    /// 建立立刻可以顯示主內容，並記錄送出工作的服務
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
