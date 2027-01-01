//
//  BLUITestHarnessMigrationTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/24.
//

import BuyLedgerShared
import Foundation
import Testing

@testable import BuyLedger

#if DEBUG

/// `BLUITestHarness` 決定種子放在哪裡與資料遷移要做到哪裡的單元測試
///
/// - Note: 準備沒有結束時關卡的串流不會結束，以時間上限讓測試失敗
@MainActor
@Suite(.timeLimit(.hangLimit))
struct BLUITestHarnessMigrationTests {

    /// 驗證只有指定遷移的 UI 測試會在主內容出現之前做完匯入的收尾
    ///
    /// - Parameters:
    ///   - arguments: App 啟動參數
    ///   - expected: 預期送出的工作
    /// - Throws: 建立或關閉共用資料庫失敗時丟出錯誤
    @Test(
        "只有指定遷移的 UI 測試先做完匯入的收尾",
        arguments: [
            ([], []),
            (["-BLUITestMigration", "switched"], []),
            (["-BLUITest"], []),
            (["-BLUITest", "-BLUITestMigration", "switched"], [.cleanUpAfterLaunch]),
            (["-BLUITest", "-BLUITestMigration", "newInstallation"], [.cleanUpAfterLaunch]),
        ] as [([String], [MigrationRequest])]
    )
    func applyMigrationPolicy_各種啟動_只有指定遷移的UI測試先做完收尾(
        arguments: [String],
        expected: [MigrationRequest]
    ) async throws {
        try await SharedTestLedger().withEnvironment { environment in
            // Given
            let requests = LockedValue<[MigrationRequest]>([])
            let configuration = BLUITestConfiguration(arguments: arguments)
            let service = BLUITestHarness(configuration: configuration).applyMigrationPolicy(
                to: makeService(recording: requests),
                environment: environment
            )

            // When
            let gate = await service.finishPreparing()

            // Then
            #expect(gate == .ready)
            #expect(requests.value == expected)
        }
    }

    /// 驗證只有沒指定遷移的 UI 測試在讀取狀態檔之前先記為已切換並退役
    ///
    /// - Parameters:
    ///   - arguments: App 啟動參數
    ///   - expectsSwitch: 是否預期已經記為切換
    /// - Throws: 建立或刪除暫存目錄失敗時丟出錯誤
    @Test(
        "只有沒指定遷移的 UI 測試先記為已切換",
        arguments: [
            ([], false),
            (["-BLUITest"], true),
            (["-BLUITest", "-BLUITestMigration", "switched"], false),
            (["-BLUITest", "-BLUITestMigration", "notSwitched"], false),
            (["-BLUITest", "-BLUITestMigration", "newInstallation"], false),
        ] as [([String], Bool)]
    )
    func stateStoreFactory_各種啟動_只有沒指定遷移的UI測試記為已切換(
        arguments: [String],
        expectsSwitch: Bool
    ) throws {
        // Given
        let directory = try TemporaryLedgerDirectory()
        let configuration = BLUITestConfiguration(arguments: arguments)
        let makeStateStore = BLUITestHarness(configuration: configuration).stateStoreFactory(
            replacing: { MigrationStateStore(directory: $0, writerBuild: $1) },
            now: { TestEnvironment().fixedNow }
        )

        // When
        let stateStore = makeStateStore(
            directory.locations.rootDirectory,
            MigrationTestValues().appVersion
        )

        // Then
        let switchTime = EpochMilliseconds(TestEnvironment().fixedNow)
        let switchedState = MigrationState(
            primaryStore: .shared,
            writerBuild: MigrationTestValues().appVersion,
            hasUnlandedSharedData: true,
            switchedAt: switchTime,
            retirement: LegacyStoreRetirement(stoppedAt: switchTime, dataThrough: switchTime)
        )
        let expected: MigrationStateStore.Access = expectsSwitch
            ? .established(switchedState)
            : .notEstablished
        #expect(stateStore.access == expected)
        try directory.remove()
    }

    /// 驗證同一個 UI 測試的資料庫重新啟動時，沿用上一次啟動留下的狀態檔
    ///
    /// - Throws: 建立或刪除暫存目錄失敗時丟出錯誤
    @Test("重新啟動時沿用上一次的狀態檔")
    func stateStoreFactory_已經有狀態檔_維持第一次的切換時間() throws {
        // Given
        let directory = try TemporaryLedgerDirectory()
        let launchTimes = [
            MigrationTestValues().launchTime,
            MigrationTestValues().launchTime.addingTimeInterval(86_400),
        ]

        // When
        let accesses = launchTimes.map { time in
            let configuration = BLUITestConfiguration(arguments: ["-BLUITest"])
            let makeStateStore = BLUITestHarness(configuration: configuration).stateStoreFactory(
                replacing: { MigrationStateStore(directory: $0, writerBuild: $1) },
                now: { time }
            )
            let stateStore = makeStateStore(
                directory.locations.rootDirectory,
                MigrationTestValues().appVersion
            )
            return stateStore.access
        }

        // Then
        let switchTime = EpochMilliseconds(MigrationTestValues().launchTime)
        let state = MigrationState(
            primaryStore: .shared,
            writerBuild: MigrationTestValues().appVersion,
            hasUnlandedSharedData: true,
            switchedAt: switchTime,
            retirement: LegacyStoreRetirement(stoppedAt: switchTime, dataThrough: switchTime)
        )
        #expect(accesses == [.established(state), .established(state)])
        try directory.remove()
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
            (["-BLUITest", "-BLUITestMigration", "newInstallation"], 512),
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
        let readAvailableCapacity = BLUITestHarness(configuration: configuration)
            .availableCapacityReader(replacing: { _ in 512 })

        // Then
        #expect(readAvailableCapacity(.temporaryDirectory) == expected)
    }

    // spectra-scenario: ui-test-launch-harness / A test that needs an aborted switch
    /// 驗證要求切換中止的啟動經正式的空間檢查而阻擋，沒有匯入也沒有切換，狀態頁帶出相同的原因
    ///
    /// - Throws: 建立裝置、關閉共用資料庫或刪除目錄失敗時丟出錯誤
    @Test("要求切換中止的啟動因為空間不足而阻擋")
    func prepare_要求切換中止_因為空間不足而阻擋() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [OrderRecord.fixture()])
        let configuration = BLUITestConfiguration(
            arguments: ["-BLUITest", "-BLUITestMigration", "notSwitched"]
        )
        var assembly = device.makeAssembly()
        let harness = BLUITestHarness(configuration: configuration)
        assembly.readAvailableCapacity = harness.availableCapacityReader(
            replacing: assembly.readAvailableCapacity
        )
        let environment = KotlinReference(assembly.environment)
        let service = harness.applyMigrationPolicy(
            to: assembly.makeRuntime().service,
            environment: environment
        )

        // When
        let gate = await service.finishPreparing()
        let status = await service.refreshStatus()
        var blockReason: LaunchBlockReason?
        if case .blocked(let block) = gate {
            blockReason = block.reason
        }

        // Then
        #expect(blockReason == .switchNotCompleted(.insufficientSpace))
        #expect(status.gate == gate)
        #expect(status.mode == .needsAttention(.insufficientSpace))
        #expect(device.state?.primaryStore == .swiftData)
        #expect(!FileManager.default.fileExists(atPath: device.sharedDatabaseURL.path))
        try await environment.object.close()
        try device.remove()
    }
}

// MARK: - Private Method

private extension BLUITestHarnessMigrationTests {

    /// 建立立刻可以顯示主內容，並記錄送出工作的服務
    ///
    /// - Parameter requests: 記下送出的工作
    /// - Returns: 遷移服務
    func makeService(recording requests: LockedValue<[MigrationRequest]>) -> MigrationService {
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
