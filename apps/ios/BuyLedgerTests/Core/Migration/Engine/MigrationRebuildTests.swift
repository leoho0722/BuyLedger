//
//  MigrationRebuildTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/24.
//

import BuyLedgerShared
import BuyLedgerSharedMigration
import Foundation
import Testing

@testable import BuyLedger

/// 比對之後重建共用資料庫、重建中斷與不可以重建的單元測試，使用真正的兩個資料庫與狀態檔
struct MigrationRebuildTests {

    // spectra-scenario: shadow-dual-write / A shared rule diverges
    // spectra-scenario: shadow-dual-write / Recovering from a mismatch
    /// 驗證共用資料庫刪除開團時漏改訂單，會記下訂單編號與欄位名稱而沒有開團名稱，重建後繼續重做寫入
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test
    func perform_共用資料庫少做一步_記下欄位後重建() async throws {
        // Given
        let device = try MigrationTestDevice(
            inserting: [
                CampaignRecord(campaign: .fixture(id: "C1", name: "四月團")),
                OrderRecord(order: .fixture(id: "A1", campaignNames: ["四月團"], photos: [photo])),
                MigrationTestDevice.makeOrderRecord(id: "A2"),
            ]
        )
        let launch = await device.launchAfterImport()
        let sharedCampaigns = SharedCampaignAdapter(environment: launch.mirroring.environment)
            .service
        var faultyCampaigns = sharedCampaigns
        faultyCampaigns.removeCampaign = { id, _ throws(PersistenceError) in
            // 名稱不符時，共用資料庫不會改寫引用它的訂單
            try await sharedCampaigns.removeCampaign(id, "其他開團")
        }
        let campaigns = CampaignMirror(
            pair: MirroredPair(
                primary: .swiftData(database: device.makeDatabase()),
                secondary: faultyCampaigns,
                mirroring: launch.mirroring
            )
        )
        let photoURL = device.locations.photosDirectory.appending(path: photo.sha256)
        let photoFileNumber = try fileNumber(of: photoURL)
        _ = try await campaigns.service.removeCampaign("C1", "四月團")
        await launch.operations.coordinator.waitUntilIdle()

        // When
        let mode = await launch.perform(.compareStores)

        // Then
        let status = try await launch.sharedStatus()
        #expect(mode == .imported)
        #expect(launch.modes.suffix(3) == [.comparing, .importing, .imported])
        // 重新匯入時另外記下訂單引用不存在的選項
        #expect(
            status.issues.filter { $0.code != "missingReference" } == [
                MigrationIssue(
                    code: "shadowRecordMismatch",
                    entity: "order",
                    reference: "A1",
                    detail: "campaignNames"
                ),
            ]
        )
        #expect(status.shadow.mismatchCount == 1)
        #expect(!status.isRebuildPending)
        #expect(try await launch.sharedChecksum() == device.legacyChecksum())
        #expect(try fileNumber(of: photoURL) == photoFileNumber)

        let orders = OrderMirror(
            database: device.makeDatabase(),
            mirroring: launch.mirroring,
            makeUUID: { UUID() }
        )
        try await orders.service.saveOrder(.fixture(id: "A3"))
        await launch.operations.coordinator.waitUntilIdle()
        #expect(try await launch.sharedStatus().recordCounts[.order] == 3)
        try await launch.terminate()
        try device.remove()
    }

    // spectra-scenario: shadow-dual-write / Rebuilding after the shared database was primary
    // spectra-scenario: shadow-dual-write / Statistics after a rebuild
    /// 驗證落地過的裝置在原地清空後重建，不移開目錄，影子期的統計不變
    ///
    /// - Throws: 建立裝置、修改共用資料庫或刪除目錄失敗時丟出錯誤
    @Test
    func perform_落地過的裝置不符_就地重建並保留統計() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        // 啟動時間的十天前
        let startTime = Date(timeIntervalSince1970: 1_797_240_615)
        try await device.launchAfterImport(at: startTime).terminate()
        try device.executeOnSharedDatabase(
            """
            INSERT INTO MigrationMeta(key, value)
            VALUES ('primarySwitchedAt', '1797300000000'), ('landedAt', '1797400000000')
            """
        )
        let launch = await device.launch(device.makeAssembly())
        try await AlignmentTestSupport.saveSharedOrders(
            [.fixture(id: "B1")],
            in: launch.operations.ledger.environment
        )

        // When
        let mode = await launch.perform(.compareStores)

        // Then
        let status = try await launch.sharedStatus()
        #expect(launch.preparedMode == .imported)
        #expect(mode == .imported)
        #expect(status.shadow.startedAt == EpochMilliseconds(startTime))
        #expect(status.shadow.mismatchCount == 1)
        #expect(status.landedAt == EpochMilliseconds(1_797_400_000_000))
        #expect(
            status.issues.map { [$0.entity, $0.reference, $0.detail] } == [
                ["order", "B1", "missingInSource"],
            ]
        )
        #expect(try device.movedAsideDirectoryNames().isEmpty)
        #expect(try await launch.sharedChecksum() == device.legacyChecksum())
        try await launch.terminate()
        try device.remove()
    }

    // spectra-scenario: shadow-dual-write / Both stores are confirmed equal after a launch that skipped the shared database
    /// 驗證比對確認兩邊相同之後不再保留共用資料庫，之後不符時就地重建而不移開
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test
    func perform_保留共用資料庫時比對相同_之後不符就地重建() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        let launch = await device.launchAfterImport()
        let stateStore = launch.operations.stateStore
        try stateStore.recordKeepsLedgerOnRebuild(true)

        // When
        let matchedMode = await launch.perform(.compareStores)
        let isKeptAfterMatching = stateStore.sequences?.keepsLedgerOnRebuild
        try await AlignmentTestSupport.saveSharedOrders(
            [.fixture(id: "B1")],
            in: launch.operations.ledger.environment
        )
        let rebuiltMode = await launch.perform(.compareStores)

        // Then
        #expect(matchedMode == .imported)
        #expect(isKeptAfterMatching == false)
        #expect(rebuiltMode == .imported)
        #expect(try await launch.sharedStatus().shadow.mismatchCount == 1)
        #expect(device.state?.pendingMoveAsideDirectoryName == nil)
        #expect(try device.movedAsideDirectoryNames().isEmpty)
        #expect(try await launch.sharedChecksum() == device.legacyChecksum())
        try await launch.terminate()
        try device.remove()
    }

    // spectra-scenario: shadow-dual-write / Interrupted before the tables are cleared
    // spectra-scenario: legacy-store-import / A rebuild was interrupted before it started
    /// 驗證記下不符之後、清空之前中斷，下次啟動直接重新匯入，不再計一次不符
    ///
    /// - Throws: 建立裝置、使用共用資料庫或刪除目錄失敗時丟出錯誤
    @Test
    func perform_清空之前中斷_下次啟動重新匯入且不再計數() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        try await interruptRebuild(on: device, isLedgerCleared: false)

        // When
        let launch = await device.launch(device.makeAssembly())
        let permission = launch.operations.coordinator.permission
        let statusBeforeImport = try await launch.sharedStatus()
        let mode = await launch.perform(.importLegacyStore)

        // Then
        let status = try await launch.sharedStatus()
        #expect(launch.preparedMode == .notImported)
        #expect(permission == .primaryOnly)
        #expect(statusBeforeImport.importCompletedAt != nil)
        #expect(statusBeforeImport.isRebuildPending)
        #expect(mode == .imported)
        #expect(!status.isRebuildPending)
        #expect(status.shadow.mismatchCount == 1)
        #expect(status.shadow.checkCount == 1)
        #expect(try await launch.sharedChecksum() == device.legacyChecksum())
        try await launch.terminate()
        try device.remove()
    }

    // spectra-scenario: shadow-dual-write / The rebuild is interrupted
    /// 驗證清空之後、匯入提交之前中斷，下次啟動從 SwiftData 重新匯入，SwiftData 沒有改變
    ///
    /// - Throws: 建立裝置、使用共用資料庫或刪除目錄失敗時丟出錯誤
    @Test
    func perform_清空之後中斷_下次啟動重新匯入() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        let legacyChecksum = try await device.legacyChecksum()
        try await interruptRebuild(on: device, isLedgerCleared: true)

        // When
        let launch = await device.launch(device.makeAssembly())
        let statusBeforeImport = try await launch.sharedStatus()
        let mode = await launch.perform(.importLegacyStore)

        // Then
        #expect(launch.preparedMode == .notImported)
        #expect(statusBeforeImport.importCompletedAt == nil)
        #expect(statusBeforeImport.recordCounts[.order] == 0)
        #expect(mode == .imported)
        #expect(try await launch.sharedStatus().shadow.mismatchCount == 1)
        #expect(try await device.legacyChecksum() == legacyChecksum)
        #expect(try await launch.sharedChecksum() == legacyChecksum)
        try await launch.terminate()
        try device.remove()
    }

    // spectra-scenario: shadow-dual-write / A rebuild cannot read SwiftData
    /// 驗證重建時讀不到 SwiftData 的紀錄或照片，共用資料庫原有的訂單與等待重建的標記都保留
    ///
    /// - Parameters:
    ///   - failingFromRead: 從第幾次讀取 SwiftData 開始失敗
    ///   - readOrderCount: 失敗之前讀出的訂單筆數，還沒讀出時為 `nil`
    /// - Throws: 建立裝置、使用共用資料庫或刪除目錄失敗時丟出錯誤
    @Test(arguments: [(3, nil), (4, 1)] as [(Int, Int?)])
    func perform_重建時讀不到SwiftData_保留共用資料庫的訂單(
        failingFromRead: Int,
        readOrderCount: Int?
    ) async throws {
        // Given
        let device = try MigrationTestDevice(
            inserting: [MigrationTestDevice.makeOrderRecord(photos: [photo])]
        )
        try await interruptRebuild(on: device, isLedgerCleared: false)
        let database = LegacyDatabaseSpy(
            device.makeDatabase(),
            failingFromRead: failingFromRead
        )
        let launch = await device.launch(device.makeAssembly(database: database))

        // When
        let mode = await launch.perform(.importLegacyStore)

        // Then
        let status = try await launch.sharedStatus()
        #expect(mode == .notImported)
        #expect(device.summaries.last?.outcome == .exportFailed)
        #expect(device.summaries.last?.recordCounts[.order] == readOrderCount)
        #expect(status.recordCounts[.order] == 1)
        #expect(status.isRebuildPending)
        #expect(try await launch.sharedChecksum() == device.legacyChecksum())
        try await launch.terminate()
        try device.remove()
    }

    /// 驗證共用資料庫少了一個照片檔時算不符，重建後照片檔恢復
    ///
    /// - Throws: 建立裝置、讀寫檔案或刪除目錄失敗時丟出錯誤
    @Test
    func perform_共用資料庫少一個照片檔_重建後補上() async throws {
        // Given
        let device = try MigrationTestDevice(
            inserting: [MigrationTestDevice.makeOrderRecord(photos: [photo])]
        )
        let launch = await device.launchAfterImport()
        let photoURL = device.locations.photosDirectory.appending(path: photo.sha256)
        try FileManager.default.removeItem(at: photoURL)

        // When
        let mode = await launch.perform(.compareStores)

        // Then
        let status = try await launch.sharedStatus()
        #expect(mode == .imported)
        #expect(
            status.issues == [
                MigrationIssue(
                    code: "shadowRecordMismatch",
                    entity: "order",
                    reference: "A0001",
                    detail: "photoFile"
                ),
            ]
        )
        #expect(status.shadow.mismatchCount == 1)
        #expect(try Data(contentsOf: photoURL) == photo)
        try await launch.terminate()
        try device.remove()
    }

    /// 驗證共用資料庫有讀不懂的金額時算資料不同，重建後恢復
    ///
    /// - Throws: 建立裝置、修改共用資料庫或刪除目錄失敗時丟出錯誤
    @Test
    func perform_共用資料庫的金額讀不懂_記下原因後重建() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        let launch = await device.launchAfterImport()
        try device.executeOnSharedDatabase("UPDATE LedgerOrder SET itemCost = 'unknown'")

        // When
        let mode = await launch.perform(.compareStores)

        // Then
        let status = try await launch.sharedStatus()
        #expect(mode == .imported)
        #expect(status.issues.map(\.code) == ["checksumUnavailable"])
        #expect(status.shadow.lastCheckOutcome == .mismatched)
        #expect(try await launch.sharedChecksum() == device.legacyChecksum())
        try await launch.terminate()
        try device.remove()
    }

    /// 驗證資料不同而空間不足時不清空共用資料庫，停止重做；下次啟動空間足夠時重新匯入
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test
    func perform_重建時空間不足_保留資料並等下次啟動() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        try await device.launchAfterImport().terminate()
        let launch = await device.launch(device.makeAssembly(availableCapacity: 0))
        try await AlignmentTestSupport.saveSharedOrders(
            [.fixture(id: "B1")],
            in: launch.operations.ledger.environment
        )

        // When
        let mode = await launch.perform(.compareStores)
        let permission = launch.operations.coordinator.permission
        let status = try await launch.sharedStatus()
        try await launch.terminate()
        let nextLaunch = await device.launch(device.makeAssembly())
        let nextMode = await nextLaunch.perform(.importLegacyStore)

        // Then
        #expect(mode == .needsAttention(.insufficientSpace))
        #expect(permission == .primaryOnly)
        #expect(status.recordCounts[.order] == 2)
        #expect(status.isRebuildPending)
        #expect(nextLaunch.preparedMode == .notImported)
        #expect(nextMode == .imported)
        #expect(try await nextLaunch.sharedChecksum() == device.legacyChecksum())
        try await nextLaunch.terminate()
        try device.remove()
    }

    /// 驗證差異沒有記進共用資料庫時不重建，停止重做並顯示需要處理，差異才不會查不到
    ///
    /// - Throws: 建立裝置、修改共用資料庫或刪除目錄失敗時丟出錯誤
    @Test
    func perform_差異沒有記下_不重建並停止重做() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        let launch = await device.launchAfterImport()
        try await AlignmentTestSupport.saveSharedOrders(
            [.fixture(id: "B1")],
            in: launch.operations.ledger.environment
        )
        try device.rejectComparisonRecords()

        // When
        let mode = await launch.perform(.compareStores)

        // Then
        let status = try await launch.sharedStatus()
        #expect(mode == .needsAttention(.sharedDatabaseUnreadable))
        #expect(launch.operations.coordinator.permission == .primaryOnly)
        #expect(status.recordCounts[.order] == 2)
        #expect(status.issues == [])
        #expect(device.summaries.count == 1)
        try await launch.terminate()
        try device.remove()
    }

    // spectra-scenario: legacy-store-import / SwiftData is empty and the shared database is not
    /// 驗證 SwiftData 沒有訂單而共用資料庫有時不重建，記下兩邊的筆數並停止重做
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test
    func perform_SwiftData沒有訂單_不重建並需要處理() async throws {
        // Given
        let device = try MigrationTestDevice(
            inserting: [MigrationTestDevice.makeOrderRecord(), CategoryRecord(name: "Snacks")]
        )
        let launch = await device.launchAfterImport()
        try device.removeLegacyRecords(of: OrderRecord.self)

        // When
        let mode = await launch.perform(.compareStores)

        // Then
        let status = try await launch.sharedStatus()
        #expect(mode == .needsAttention(.legacyStoreEmpty))
        #expect(launch.operations.coordinator.permission == .primaryOnly)
        #expect(
            status.issues == [
                MigrationIssue(
                    code: "legacyStoreEmpty",
                    entity: "order",
                    reference: "",
                    detail: "source=0 shared=1"
                ),
            ]
        )
        #expect(status.shadow.lastCheckOutcome == .legacyStoreEmpty)
        #expect(status.shadow.mismatchCount == 0)
        #expect(status.recordCounts[.order] == 1)
        #expect(device.summaries.count == 1)
        try await launch.terminate()
        try device.remove()
    }

    // spectra-scenario: legacy-store-import / SwiftData is empty and the shared database is not
    /// 驗證 SwiftData 沒有訂單時，沒有完成標記或等待重建的共用資料庫也不清空
    ///
    /// - Parameter isImportCompleted: 是否有匯入完成的標記，有標記時改成等待重建
    /// - Throws: 建立裝置、修改任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test(arguments: [false, true])
    func perform_SwiftData沒有訂單時匯入_不清空共用資料庫(isImportCompleted: Bool) async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        if isImportCompleted {
            try await interruptRebuild(on: device, isLedgerCleared: false)
        } else {
            try await device.launchAfterImport().terminate()
            try device.executeOnSharedDatabase(
                "DELETE FROM MigrationMeta WHERE key = 'importCompletedAt'"
            )
        }
        try device.removeLegacyRecords(of: OrderRecord.self)
        let launch = await device.launch(device.makeAssembly())

        // When
        let mode = await launch.perform(.importLegacyStore)

        // Then
        #expect(launch.preparedMode == .needsAttention(.legacyStoreEmpty))
        #expect(mode == .needsAttention(.legacyStoreEmpty))
        #expect(try await launch.sharedStatus().recordCounts[.order] == 1)
        #expect(device.summaries.count == 1)
        try await launch.terminate()
        try device.remove()
    }

    /// 驗證兩邊都沒有訂單時照常匯入與比對
    ///
    /// - Throws: 建立裝置、讀取共用資料庫或刪除目錄失敗時丟出錯誤
    @Test
    func perform_兩邊都沒有訂單_照常匯入與比對() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [CategoryRecord(name: "Snacks")])
        let launch = await device.launchAfterImport()

        // When
        let mode = await launch.perform(.compareStores)

        // Then
        #expect(mode == .imported)
        #expect(try await launch.sharedStatus().shadow.lastCheckOutcome == .matched)
        try await launch.terminate()
        try device.remove()
    }
}

// MARK: - Computed Properties

private extension MigrationRebuildTests {

    /// 測試用的照片內容
    var photo: Data { Data([1, 2, 3]) }
}

// MARK: - Private Method

private extension MigrationRebuildTests {

    /// 匯入後記下一次不符，在重建完成之前結束這次啟動
    ///
    /// - Parameters:
    ///   - device: 還沒匯入的裝置
    ///   - isLedgerCleared: 是否已經清空共用資料庫的帳本
    /// - Throws: 使用或關閉共用資料庫失敗時丟出錯誤
    func interruptRebuild(on device: MigrationTestDevice, isLedgerCleared: Bool) async throws {
        let launch = await device.launchAfterImport()
        #expect(
            await launch.operations.ledger.recordComparison(
                LedgerComparisonResult(outcome: .mismatched, issues: [])
            )
        )
        try await launch.terminate()
        if isLedgerCleared {
            // 清空之後、寫入新的資料之前中斷，留下的是空的帳本，而且沒有完成與等待重建的標記
            try device.executeOnSharedDatabase("DELETE FROM LedgerOrder")
            try device.executeOnSharedDatabase(
                """
                DELETE FROM MigrationMeta
                WHERE key IN ('importCompletedAt', 'importSourceChecksum', 'importAppVersion',
                              'importEntityCounts', 'shadowRebuildPending')
                """
            )
        }
    }

    /// 讀取檔案的編號，檔案重寫後會改變
    ///
    /// - Parameter url: 檔案的位置
    /// - Returns: 檔案在檔案系統的編號
    /// - Throws: 檔案不在或讀不出屬性時丟出錯誤
    func fileNumber(of url: URL) throws -> Int {
        let attributes = try FileManager.default.attributesOfItem(atPath: url.path)
        return try #require(attributes[.systemFileNumber] as? Int)
    }
}
