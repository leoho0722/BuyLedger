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

/// 切換時發現兩邊不同而重建共用資料庫、重建中斷與不可以重建的單元測試，使用真正的兩個資料庫與狀態檔
struct MigrationRebuildTests {

    /// 驗證共用資料庫的訂單少了開團時，會記下訂單編號與欄位名稱而沒有開團名稱，重建後兩邊相同，照片檔不重寫
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test
    func perform_共用資料庫少一個欄位_記下欄位後重建並切換() async throws {
        // Given
        let device = try MigrationTestDevice(
            inserting: [
                CampaignRecord(campaign: .fixture(id: "C1", name: "四月團")),
                OrderRecord(order: .fixture(id: "A1", campaignNames: ["四月團"], photos: [photo])),
                MigrationTestDevice.makeOrderRecord(id: "A2"),
            ]
        )
        try await device.importLegacyStore()
        try device.executeOnSharedDatabase("DELETE FROM OrderCampaign")
        let photoURL = device.locations.photosDirectory.appending(path: photo.sha256)
        let photoFileNumber = try fileNumber(of: photoURL)

        // When
        let launch = await device.launch()

        // Then
        #expect(launch.preparedMode == .sharedPrimary)
        #expect(device.summaries.map(\.outcome) == [.completed, .completed])
        // 匯入時另外記下訂單引用不存在的選項
        #expect(
            try await launch.sharedStatus().issues.filter { $0.code != "missingReference" } == [
                MigrationIssue(
                    code: "shadowRecordMismatch",
                    entity: "order",
                    reference: "A1",
                    detail: "campaignNames"
                ),
            ]
        )
        #expect(try await launch.sharedChecksum() == device.legacyChecksum())
        #expect(try fileNumber(of: photoURL) == photoFileNumber)
        try await launch.terminate()
        try device.remove()
    }

    // spectra-scenario: legacy-store-import / Rebuilding after a landing
    /// 驗證改回以 SwiftData 為主的裝置再切換時，在原地清空後重建，不移開目錄
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test
    func perform_改回SwiftData之後兩邊不同_就地重建並切換() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        try await device.switchToSharedLedger { orders in
            try await orders.putOrder(.fixture(id: "B1"))
        }
        try device.rollBackToLegacyStore()

        // When
        let launch = await device.launch(
            at: MigrationTestDevice.nextDayTime.addingTimeInterval(3_600)
        )

        // Then
        let status = try await launch.sharedStatus()
        #expect(launch.preparedMode == .sharedPrimary)
        #expect(status.landedAt == EpochMilliseconds(MigrationTestDevice.nextDayTime))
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

    /// 驗證共用資料庫可能是唯一有訂單的一份，但比對確認兩邊相同時，不移開就切換，之後也不再保留
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test
    func perform_要保留共用資料庫而兩邊相同_不移開就切換() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        try await device.importLegacyStore()
        try MigrationStateStoreTestSupport.writeSequences(
            MigrationSequences(keepsLedgerOnRebuild: true),
            in: device.locations.rootDirectory
        )

        // When
        let launch = await device.launch()

        // Then
        #expect(launch.preparedMode == .sharedPrimary)
        #expect(launch.operations.stateStore.sequences == nil)
        #expect(device.summaries.count == 1)
        #expect(try device.movedAsideDirectoryNames().isEmpty)
        try await launch.terminate()
        try device.remove()
    }

    // spectra-scenario: legacy-store-import / A rebuild was interrupted before it started
    /// 驗證記下不符之後、清空之前中斷，下次啟動直接重新匯入，不再比對出一次不符
    ///
    /// - Throws: 建立裝置、使用共用資料庫或刪除目錄失敗時丟出錯誤
    @Test
    func perform_清空之前中斷_下次啟動重新匯入並切換() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        try await interruptRebuild(on: device, isLedgerCleared: false)
        let completedAt = try device.sharedMeta("importCompletedAt")
        let isPending = try device.sharedMeta("shadowRebuildPending") != nil

        // When
        let launch = await device.launch()

        // Then
        let status = try await launch.sharedStatus()
        #expect(completedAt != nil)
        #expect(isPending)
        #expect(launch.preparedMode == .sharedPrimary)
        #expect(device.summaries.map(\.outcome) == [.completed, .completed])
        #expect(!status.isRebuildPending)
        #expect(status.issues == [])
        #expect(try await launch.sharedChecksum() == device.legacyChecksum())
        try await launch.terminate()
        try device.remove()
    }

    /// 驗證清空之後、匯入提交之前中斷，下次啟動從 SwiftData 重新匯入，SwiftData 沒有改變
    ///
    /// - Throws: 建立裝置、使用共用資料庫或刪除目錄失敗時丟出錯誤
    @Test
    func perform_清空之後中斷_下次啟動重新匯入並切換() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        let legacyChecksum = try await device.legacyChecksum()
        try await interruptRebuild(on: device, isLedgerCleared: true)

        // When
        let launch = await device.launch()

        // Then
        #expect(launch.preparedMode == .sharedPrimary)
        #expect(device.summaries.map(\.outcome) == [.completed, .completed])
        #expect(try await device.legacyChecksum() == legacyChecksum)
        #expect(try await launch.sharedChecksum() == legacyChecksum)
        try await launch.terminate()
        try device.remove()
    }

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

        // When
        let launch = await device.launch(database: database)

        // Then
        let status = try await launch.sharedStatus()
        #expect(launch.blockReason == .switchNotCompleted(.switchAborted))
        #expect(device.summaries.last?.outcome == .exportFailed)
        #expect(device.summaries.last?.recordCounts[.order] == readOrderCount)
        #expect(status.orderCount == 1)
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
        try await device.importLegacyStore()
        try device.removeSharedPhotoFile(of: photo)

        // When
        let launch = await device.launch()

        // Then
        #expect(launch.preparedMode == .sharedPrimary)
        #expect(
            try await launch.sharedStatus().issues == [
                MigrationIssue(
                    code: "shadowRecordMismatch",
                    entity: "order",
                    reference: "A0001",
                    detail: "photoFile"
                ),
            ]
        )
        #expect(device.hasSharedPhotoFile(of: photo))
        #expect(try await launch.sharedChecksum() == device.legacyChecksum())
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
        try await device.importLegacyStore()
        try device.executeOnSharedDatabase("UPDATE LedgerOrder SET itemCost = 'unknown'")

        // When
        let launch = await device.launch()

        // Then
        #expect(launch.preparedMode == .sharedPrimary)
        #expect(try await launch.sharedStatus().issues.map(\.code) == ["checksumUnavailable"])
        #expect(try await launch.sharedChecksum() == device.legacyChecksum())
        try await launch.terminate()
        try device.remove()
    }

    /// 驗證資料不同而空間不足時不清空共用資料庫，也不切換；下次啟動空間足夠時重新匯入並切換
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test
    func perform_重建時空間不足_保留資料並等下次啟動() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        try await device.importLegacyStore()
        try device.changeSharedOrders()

        // When
        let blockedLaunch = await device.launch(availableCapacity: 0)
        let status = try await blockedLaunch.sharedStatus()
        try await blockedLaunch.terminate()
        let notes = try SQLiteTestDatabase.firstColumnValues(
            of: "SELECT notes FROM LedgerOrder",
            at: device.sharedDatabaseURL
        )
        let launch = await device.launch()

        // Then
        #expect(blockedLaunch.blockReason == .switchNotCompleted(.insufficientSpace))
        #expect(status.isRebuildPending)
        #expect(notes == ["changed"])
        #expect(launch.preparedMode == .sharedPrimary)
        #expect(try await launch.sharedChecksum() == device.legacyChecksum())
        try await launch.terminate()
        try device.remove()
    }

    // spectra-scenario: legacy-store-import / SwiftData is empty and the shared database is not
    /// 驗證 SwiftData 沒有訂單時，沒有完成標記或等待重建的共用資料庫也不清空
    ///
    /// - Parameter isImportCompleted: 是否有匯入完成的標記，有標記時改成等待重建
    /// - Throws: 建立裝置、修改任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test(arguments: [false, true])
    func perform_SwiftData沒有訂單_不清空共用資料庫(isImportCompleted: Bool) async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        if isImportCompleted {
            try await interruptRebuild(on: device, isLedgerCleared: false)
        } else {
            try await device.importLegacyStore()
            try device.setSharedMeta("importCompletedAt", to: nil)
        }
        try device.removeLegacyRecords(of: OrderRecord.self)

        // When
        let launch = await device.launch()

        // Then
        #expect(launch.blockReason == .legacyStoreEmpty(canRestore: isImportCompleted))
        #expect(launch.preparedMode == .needsAttention(.legacyStoreEmpty))
        #expect(try await launch.sharedStatus().orderCount == 1)
        #expect(device.summaries.count == 1)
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
        try await device.importLegacyStore()
        let ledger = device.makeAssembly().makeOperations().ledger
        try #require(await ledger.open().status != nil)
        #expect(
            await ledger.recordComparison(
                LedgerComparisonResult(outcome: .mismatched, issues: [])
            )
        )
        try await ledger.environment.object.close()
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
