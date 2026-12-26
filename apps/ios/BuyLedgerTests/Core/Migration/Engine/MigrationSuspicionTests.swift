//
//  MigrationSuspicionTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/24.
//

import BuyLedgerShared
import Foundation
import Testing

@testable import BuyLedger

/// 上次啟動留下疑點時，在主內容出現之前取快照比對的單元測試，使用真正的兩個資料庫與狀態檔
struct MigrationSuspicionTests {

    // spectra-scenario: shadow-dual-write / The app is terminated before a shared write
    /// 驗證存檔後還沒重做就終止，下次啟動不等隔天就比對，算佇列遺失而不算不符
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test
    func perform_重做之前終止_啟動時比對並算佇列遺失() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        try await terminateBeforeSharedWrite(on: device)

        // When
        let launch = await device.launch(device.makeAssembly())

        // Then
        let status = try await launch.sharedStatus()
        #expect(launch.preparedMode == .imported)
        #expect(status.shadow.checkCount == 2)
        #expect(status.shadow.queueLostCount == 1)
        #expect(status.shadow.mismatchCount == 0)
        // 重新匯入時另外記下訂單引用不存在的選項
        #expect(
            status.issues.filter { $0.code != "missingReference" } == [
                MigrationIssue(
                    code: "shadowRecordMismatch",
                    entity: "order",
                    reference: "A0002",
                    detail: "missingInShared"
                ),
            ]
        )
        #expect(status.recordCounts[.order] == 2)
        #expect(launch.operations.coordinator.permission == .shadow)
        try await launch.terminate()
        try device.remove()
    }

    // spectra-scenario: shadow-dual-write / The app is terminated before a shared write
    /// 驗證啟動時的比對在讀完 SwiftData 的快照之後、比對結束之前就讓主內容出現
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test
    func perform_啟動時有疑點_比對中就讓主內容出現() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        try await terminateBeforeSharedWrite(on: device)

        // When
        let launch = await device.launch(device.makeAssembly())

        // Then
        let firstReadyStatus = try #require(launch.statuses.first { $0.gate == .ready })
        #expect(firstReadyStatus.mode == .comparing)
        #expect(launch.modes == [.notImported, .imported, .comparing, .importing, .imported])
        #expect(launch.status.report != nil)
        try await launch.terminate()
        try device.remove()
    }

    // spectra-scenario: shadow-dual-write / A lost write is followed by an applied write
    /// 驗證遺失的寫入之後又有一筆重做成功，比對結束之前再次終止，下次啟動仍然比對並算佇列遺失
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test
    func perform_遺失之後有寫入重做成功_仍然比對() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        try await terminateBeforeSharedWrite(on: device)
        // 取代比對：還沒結清就開始重做，再寫入一筆後終止
        let operations = device.makeAssembly().makeOperations()
        _ = await operations.ledger.open()
        await operations.coordinator.resume(settlingThrough: nil)
        await operations.coordinator.write(primary: {}, secondary: { .same }, onUnknownOutcome: {})
        await operations.coordinator.waitUntilIdle()
        try await operations.ledger.environment.object.close()

        // When
        let launch = await device.launch(device.makeAssembly())

        // Then
        #expect(try await launch.sharedStatus().shadow.queueLostCount == 1)
        #expect(launch.operations.coordinator.suspicion == nil)
        try await launch.terminate()
        try device.remove()
    }

    // spectra-scenario: shadow-dual-write / The app is terminated before a different result is compared
    /// 驗證寫入的結果不同而還沒比對就終止，同一天再啟動仍然比對並算一次不符
    ///
    /// - Throws: 建立裝置、讀取共用資料庫或刪除目錄失敗時丟出錯誤
    @Test
    func perform_結果不同後終止_啟動時比對並算不符() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        let firstLaunch = await device.launchAfterImport()
        _ = await firstLaunch.perform(.compareStoresDaily)
        let difference = ReturnedContentDifference(
            legacyCode: "succeeded",
            sharedCode: "succeeded",
            fieldNames: ["name"]
        )
        await firstLaunch.operations.coordinator.write(
            primary: {},
            secondary: { .different(difference) },
            onUnknownOutcome: {}
        )
        await firstLaunch.operations.coordinator.waitUntilIdle()
        try await firstLaunch.terminate()

        // When
        let launch = await device.launch(device.makeAssembly())

        // Then
        let shadow = try await launch.sharedStatus().shadow
        #expect(shadow.checkCount == 2)
        #expect(shadow.mismatchCount == 1)
        #expect(shadow.lastCheckOutcome == .resultMismatched)
        #expect(launch.operations.coordinator.suspicion == nil)
        #expect(device.summaries.count == 1)
        try await launch.terminate()
        try device.remove()
    }

    // spectra-scenario: shadow-dual-write / The SwiftData write fails before a termination
    /// 驗證 SwiftData 寫入失敗不算疑點，下次啟動直接開始重做，不因此比對
    ///
    /// - Throws: 建立裝置、讀取共用資料庫或刪除目錄失敗時丟出錯誤
    @Test
    func perform_SwiftData寫入失敗後終止_啟動時不比對() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        let firstLaunch = await device.launchAfterImport()
        await #expect(throws: PersistenceError.self) {
            try await firstLaunch.operations.coordinator.write(
                primary: { () async throws(PersistenceError) in
                    throw .saveFailed(underlying: TestErrors.makeUnderlyingError(message: "失敗"))
                },
                secondary: { .same },
                onUnknownOutcome: {}
            )
        }
        await firstLaunch.operations.coordinator.waitUntilIdle()
        try await firstLaunch.terminate()

        // When
        let launch = await device.launch(device.makeAssembly())

        // Then
        #expect(launch.modes == [.notImported, .imported])
        #expect(launch.operations.coordinator.permission == .shadow)
        #expect(try await launch.sharedStatus().shadow.checkCount == 0)
        try await launch.terminate()
        try device.remove()
    }

    /// 驗證已經匯入但沒有序號檔時 (從還沒有雙寫的版本更新)，啟動時比對，共用資料庫過時才重建
    ///
    /// - Parameter isOutdated: 更新之前是否又存過訂單
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test(arguments: [false, true])
    func perform_沒有序號檔_啟動時比對並在過時時重建(isOutdated: Bool) async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        try await device.launchAfterImport().terminate()
        try FileManager.default.removeItem(
            at: MigrationStateStoreTestSupport.sequenceFileURL(
                in: device.locations.rootDirectory
            )
        )
        try device.executeOnSharedDatabase(
            "DELETE FROM MigrationMeta WHERE key = 'shadowStartedAt'"
        )
        if isOutdated {
            try device.insert([MigrationTestDevice.makeOrderRecord(id: "A0002")])
        }

        // When
        let launch = await device.launch(device.makeAssembly())

        // Then
        let status = try await launch.sharedStatus()
        #expect(launch.preparedMode == .imported)
        #expect(status.shadow.lastCheckOutcome == (isOutdated ? .queueLost : .matched))
        #expect(status.shadow.startedAt == EpochMilliseconds(MigrationTestDevice.launchTime))
        #expect(status.recordCounts[.order] == (isOutdated ? 2 : 1))
        #expect(device.summaries.count == (isOutdated ? 2 : 1))
        #expect(launch.operations.coordinator.permission == .shadow)
        try await launch.terminate()
        try device.remove()
    }

    /// 驗證上次沒有記下影子期開始的時間時，啟動後補上，不因此比對
    ///
    /// - Throws: 建立裝置、修改共用資料庫或刪除目錄失敗時丟出錯誤
    @Test
    func perform_沒有影子期開始的時間_啟動時補上() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        try await device.launchAfterImport().terminate()
        try device.executeOnSharedDatabase(
            "DELETE FROM MigrationMeta WHERE key = 'shadowStartedAt'"
        )

        // When
        let launch = await device.launch(device.makeAssembly())

        // Then
        let shadow = try await launch.sharedStatus().shadow
        #expect(shadow.startedAt == EpochMilliseconds(MigrationTestDevice.launchTime))
        #expect(shadow.checkCount == 0)
        try await launch.terminate()
        try device.remove()
    }
}

// MARK: - Private Method

private extension MigrationSuspicionTests {

    /// 匯入並比對過一次，再存一筆訂單，在共用資料庫重做之前終止
    ///
    /// - Parameter device: 還沒匯入的裝置
    /// - Throws: 寫入 SwiftData 或關閉共用資料庫失敗時丟出錯誤
    func terminateBeforeSharedWrite(on device: MigrationTestDevice) async throws {
        let launch = await device.launchAfterImport()
        _ = await launch.perform(.compareStoresDaily)
        // 停在快照時，之後的寫入都不會重做
        _ = await launch.operations.coordinator.takeSnapshot {}
        let orders = OrderMirror(
            database: device.makeDatabase(),
            mirroring: launch.mirroring,
            makeUUID: { UUID() }
        )
        try await orders.service.saveOrder(.fixture(id: "A0002"))
        try await launch.terminate()
    }
}
