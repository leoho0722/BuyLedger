//
//  MigrationImportFlowTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/24.
//

import BuyLedgerShared
import BuyLedgerSharedMigration
import Foundation
import SwiftData
import Testing

@testable import BuyLedger

/// 啟動時的匯入、中斷後重做與使用者重試的單元測試，使用真正的共用資料庫、狀態檔與冷備份
struct MigrationImportFlowTests {

    // spectra-scenario: legacy-store-import / A new device
    // spectra-scenario: legacy-store-import / Writing the original cold backup
    // spectra-scenario: legacy-store-import / A successful import
    /// 驗證第一次啟動先備份再匯入，兩邊筆數相同，而且沒有記錄任何問題
    ///
    /// - Throws: 建立裝置、讀取狀態或刪除目錄失敗時丟出錯誤
    @Test
    func perform_全新裝置_先備份再匯入並切換() async throws {
        // Given
        let device = try MigrationTestDevice(
            inserting: [
                CategoryRecord(name: "Snacks"),
                MigrationTestDevice.makeOrderRecord(photos: [Data([1, 2, 3])]),
                MigrationTestDevice.makeOrderRecord(id: "A0002", currency: .jpy),
            ]
        )

        // When
        let launch = await device.launch(device.makeAssembly())
        let mode = await launch.perform(.refreshReport)

        // Then
        let status = try await launch.sharedStatus()
        let launchTime = EpochMilliseconds(MigrationTestDevice.launchTime)
        #expect(launch.modes == [.notImported, .importing, .sharedPrimary])
        #expect(mode == .sharedPrimary)
        #expect(launch.status.report?.ledger.status == status)
        #expect(status.importCompletedAt == launchTime)
        #expect(status.lastImportOutcome == .completed)
        #expect(status.recordCounts[.order] == 2)
        #expect(status.recordCounts[.category] == 1)
        #expect(status.issues == [])
        let backups = try device.entryNames(in: device.locations.backupsDirectory)
        #expect(backups == ["original-20261224T093015123Z"])
        #expect(
            device.stateAccess == .established(
                MigrationState(
                    primaryStore: .shared,
                    writerBuild: MigrationTestDevice.appVersion,
                    hasUnlandedSharedData: true,
                    switchedAt: launchTime,
                    retirement: LegacyStoreRetirement(
                        stoppedAt: launchTime,
                        dataThrough: launchTime
                    )
                )
            )
        )
        try await launch.terminate()
        try device.remove()
    }

    /// 驗證資料只在記憶體時略過冷備份，仍然匯入並切換
    ///
    /// - Throws: 建立裝置或刪除目錄失敗時丟出錯誤
    @Test
    func perform_資料只在記憶體_略過備份並匯入() async throws {
        // Given
        let device = try MigrationTestDevice(
            inserting: [MigrationTestDevice.makeOrderRecord()],
            isStoredInMemoryOnly: true
        )

        // When
        let launch = await device.launch(device.makeAssembly(availableCapacity: nil))

        // Then
        #expect(launch.preparedMode == .sharedPrimary)
        #expect(device.summaries.map(\.outcome) == [.completed])
        #expect(try device.entryNames(in: device.locations.backupsDirectory).isEmpty)
        try await launch.terminate()
        try device.remove()
    }

    // spectra-scenario: legacy-store-import / The app is terminated during the import
    /// 驗證照片放好之後才中斷的匯入在下次啟動重新做完，照片檔不重寫，也不算一次失敗
    ///
    /// - Throws: 建立裝置、使用共用資料庫、讀寫檔案或刪除目錄失敗時丟出錯誤
    @Test
    func perform_匯入中斷後重新啟動_沿用照片檔並完成() async throws {
        // Given
        let photo = Data([1, 2, 3])
        let device = try MigrationTestDevice(
            inserting: [MigrationTestDevice.makeOrderRecord(photos: [photo])]
        )
        try await interruptImport(on: device, afterStoring: [photo, Data([9])])
        let photoURLs = try makePhotosOld(on: device)
        try #require(photoURLs.count == 2)
        let failureCount = try device.sharedMeta("importConsecutiveFailures")
        let outcome = try device.sharedMeta("importLastOutcome")

        // When
        let launch = await device.launch(device.makeAssembly())

        // Then
        #expect(failureCount == nil)
        #expect(outcome == nil)
        #expect(launch.preparedMode == .sharedPrimary)
        #expect(device.summaries.map(\.outcome) == [.completed])
        // 重做期間不清理照片，沒有訂單使用的那一張也還在
        #expect(try photoURLs.map { try modificationDate(of: $0) } == [oldDate, oldDate])
        try await launch.terminate()
        try device.remove()
    }

    /// 驗證主內容出現之後會清掉沒有訂單使用的舊照片檔，使用中的照片檔不動
    ///
    /// - Throws: 建立裝置、使用共用資料庫、讀寫檔案或刪除目錄失敗時丟出錯誤
    @Test
    func perform_切換完成後的啟動_清掉沒有使用的舊照片() async throws {
        // Given
        let photo = Data([1, 2, 3])
        let device = try MigrationTestDevice(
            inserting: [MigrationTestDevice.makeOrderRecord(photos: [photo])]
        )
        try await interruptImport(on: device, afterStoring: [photo, Data([9])])
        try await device.switchToSharedStore(at: MigrationTestDevice.launchTime)
        let photoCount = try makePhotosOld(on: device).count

        // When
        let launch = await device.launch(device.makeAssembly())
        let mode = await launch.perform(.cleanUpAfterLaunch)

        // Then
        #expect(photoCount == 2)
        #expect(mode == .sharedPrimary)
        #expect(try device.entryNames(in: device.locations.photosDirectory) == [photo.sha256])
        try await launch.terminate()
        try device.remove()
    }

    // spectra-scenario: legacy-store-import / Three failures in a row
    // spectra-scenario: migration-diagnostics / Re-checking after three failures
    /// 驗證連續失敗三次後啟動不再自動匯入，修正資料並重試後完成匯入與切換
    ///
    /// - Throws: 建立裝置、修改資料或刪除目錄失敗時丟出錯誤
    @Test
    func perform_連續失敗三次_使用者重試才再匯入() async throws {
        // Given
        let device = try MigrationTestDevice(
            inserting: [CategoryRecord(name: "Snacks"), CategoryRecord(name: "Snacks")]
        )
        var modes: [MigrationMode] = []
        for _ in 1...3 {
            let launch = await device.launch(device.makeAssembly())
            modes.append(launch.preparedMode)
            try await launch.terminate()
        }
        let launch = await device.launch(device.makeAssembly())
        let automaticSummaryCount = device.summaries.count

        // When
        try removeOneCategory(from: device.container)
        let retriedMode = await launch.perform(
            .resolveBlock(.retry, reason: .switchAborted(.repeatedFailures))
        )

        // Then
        #expect(
            modes == [
                .needsAttention(.switchAborted),
                .needsAttention(.switchAborted),
                .needsAttention(.repeatedFailures),
            ]
        )
        #expect(launch.preparedMode == .needsAttention(.repeatedFailures))
        #expect(automaticSummaryCount == 3)
        #expect(launch.modes.contains(.importing))
        #expect(device.summaries.last?.outcome == .completed)
        #expect(retriedMode == .sharedPrimary)
        #expect(try await launch.sharedStatus().consecutiveImportFailures == 0)
        try await launch.terminate()
        try device.remove()
    }

    /// 驗證重試時資料仍有問題，失敗次數接著累計，不從零開始
    ///
    /// - Throws: 建立裝置或刪除目錄失敗時丟出錯誤
    @Test
    func perform_重試仍然失敗_失敗次數接著累計() async throws {
        // Given
        let device = try MigrationTestDevice(
            inserting: [CategoryRecord(name: "Snacks"), CategoryRecord(name: "Snacks")]
        )
        for _ in 1...2 {
            try await device.launch(device.makeAssembly()).terminate()
        }
        let launch = await device.launch(device.makeAssembly())

        // When
        let mode = await launch.perform(
            .resolveBlock(.retry, reason: .switchAborted(.repeatedFailures))
        )

        // Then
        let status = try await launch.sharedStatus()
        #expect(launch.preparedMode == .needsAttention(.repeatedFailures))
        #expect(mode == .needsAttention(.repeatedFailures))
        #expect(status.consecutiveImportFailures == 4)
        #expect(status.lastImportOutcome == .anomaliesFound)
        try await launch.terminate()
        try device.remove()
    }

    // spectra-scenario: legacy-store-import / Repeated interruptions stop automatic retries
    /// 驗證連續五次匯入沒有結束就中斷後啟動不再自動匯入，使用者重試後完成並清除次數
    ///
    /// - Throws: 建立裝置、寫入狀態檔或刪除目錄失敗時丟出錯誤
    @Test
    func perform_連續五次匯入中斷_使用者重試才再匯入() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        let store = MigrationStateStore(
            directory: device.locations.rootDirectory,
            writerBuild: MigrationTestDevice.appVersion
        )
        try store.establish(from: .missing)
        for _ in 1...5 {
            // 只記下開始，等同匯入中途被終止
            try store.recordImportStart()
        }
        let launch = await device.launch(device.makeAssembly())
        let automaticSummaryCount = device.allSummaries.count

        // When
        let retriedMode = await launch.perform(
            .resolveBlock(.retry, reason: .switchAborted(.repeatedInterruptions))
        )

        // Then
        #expect(launch.preparedMode == .needsAttention(.repeatedInterruptions))
        #expect(automaticSummaryCount == 0)
        #expect(device.summaries.map(\.outcome) == [.completed])
        #expect(retriedMode == .sharedPrimary)
        #expect(device.state?.unfinishedImportCount == 0)
        try await launch.terminate()
        try device.remove()
    }

    // spectra-scenario: legacy-store-import / Repeated interruptions stop automatic retries
    /// 驗證讀取 SwiftData 時，狀態檔已經計入這次匯入，切換之後移除
    ///
    /// - Throws: 建立裝置或刪除目錄失敗時丟出錯誤
    @Test
    func perform_匯入進行中_狀態檔已計入一次() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        let accessDuringImport = LockedValue<MigrationStateStore.Access?>(nil)
        let database = LegacyDatabaseSpy(
            device.makeDatabase(),
            afterRead: {
                accessDuringImport.setValue(device.stateAccess)
            }
        )

        // When
        let launch = await device.launch(device.makeAssembly(database: database))

        // Then
        var importingState = idleState
        importingState.unfinishedImportCount = 1
        #expect(launch.preparedMode == .sharedPrimary)
        #expect(accessDuringImport.value == .established(importingState))
        #expect(device.state?.unfinishedImportCount == 0)
        try await launch.terminate()
        try device.remove()
    }

    // spectra-scenario: legacy-store-import / Three failures in a row
    /// 驗證匯入以失敗結束時算一次失敗，不算中斷
    ///
    /// - Throws: 建立裝置或刪除目錄失敗時丟出錯誤
    @Test
    func perform_匯入以失敗結束_不計入中斷次數() async throws {
        // Given
        let device = try MigrationTestDevice(
            inserting: [CategoryRecord(name: "Snacks"), CategoryRecord(name: "Snacks")]
        )

        // When
        let launch = await device.launch(device.makeAssembly())

        // Then
        #expect(launch.blockReason == .switchAborted(.switchAborted))
        #expect(try await launch.sharedStatus().consecutiveImportFailures == 1)
        #expect(device.stateAccess == .established(idleState))
        try await launch.terminate()
        try device.remove()
    }

    // spectra-scenario: legacy-store-import / The backup is interrupted
    /// 驗證上次寫到一半的冷備份不當成完整的備份，匯入之前刪掉
    ///
    /// - Throws: 建立裝置、建立目錄或刪除目錄失敗時丟出錯誤
    @Test
    func perform_有寫到一半的冷備份_重新備份並刪掉() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        let unfinishedURL = device.locations.backupsDirectory.appending(path: ".partial-1")
        try FileManager.default.createDirectory(
            at: unfinishedURL,
            withIntermediateDirectories: true
        )

        // When
        let launch = await device.launch(device.makeAssembly())

        // Then
        #expect(launch.preparedMode == .sharedPrimary)
        #expect(
            try device.entryNames(in: device.locations.backupsDirectory)
                == ["original-20261224T093015123Z"]
        )
        #expect(!FileManager.default.fileExists(atPath: unfinishedURL.path))
        try await launch.terminate()
        try device.remove()
    }
}

// MARK: - Computed Properties

private extension MigrationImportFlowTests {

    /// 還沒切換、沒有匯入正在進行時的狀態檔
    var idleState: MigrationState {
        MigrationState(
            primaryStore: .swiftData,
            writerBuild: MigrationTestDevice.appVersion,
            hasUnlandedSharedData: false
        )
    }

    /// 早於清理期限的修改時間：啟動時間的 8 天前
    var oldDate: Date {
        Date(timeIntervalSince1970: 1_797_413_415)
    }
}

// MARK: - Private Method

private extension MigrationImportFlowTests {

    /// 在另一次啟動開始匯入，放好照片之後、寫入帳本之前結束
    ///
    /// - Parameters:
    ///   - device: 要匯入的裝置
    ///   - photos: 已經放好的照片，都屬於編號 `A0001` 的訂單
    /// - Throws: 讀取 SwiftData、使用共用資料庫或寫檔失敗時丟出錯誤
    func interruptImport(
        on device: MigrationTestDevice,
        afterStoring photos: [Data]
    ) async throws {
        let operations = device.makeAssembly().makeOperations()
        await operations.preparer.establishState(from: .missing)
        let session = operations.ledger.makeImportSession()
        let snapshot = try LegacyLedgerSnapshot(context: ModelContext(device.container))
        let converter = LegacyRecordConverter()
        let orders = try snapshot.orders.map { try converter.convert($0, itemID: \.id) }
        #expect(try await session.object.begin() == nil)
        #expect(try await session.object.appendOrders(orders: orders) == nil)
        for (position, photo) in photos.enumerated() {
            let stagingURL = URL(filePath: session.object.photoStagingDirectory)
                .appending(path: "\(position)")
            try photo.write(to: stagingURL)
            let outcome = try await session.object.appendPhoto(
                orderId: "A0001",
                position: Int32(position),
                stagingPath: stagingURL.path
            )
            #expect(outcome == nil)
        }
        try await operations.ledger.environment.object.close()
    }

    /// 把已放好的照片檔的修改時間改到清理期限之前
    ///
    /// - Parameter device: 照片檔所在的裝置
    /// - Returns: 全部照片檔
    /// - Throws: 讀取目錄或修改檔案屬性失敗時丟出錯誤
    func makePhotosOld(on device: MigrationTestDevice) throws -> [URL] {
        try device.entryNames(in: device.locations.photosDirectory).map { name in
            let url = device.locations.photosDirectory.appending(path: name)
            try FileManager.default.setAttributes(
                [.modificationDate: oldDate],
                ofItemAtPath: url.path
            )
            return url
        }
    }

    /// 讀取檔案的修改時間
    ///
    /// - Parameter url: 檔案的位置
    /// - Returns: 修改時間，檔案不存在時為 `nil`
    /// - Throws: 讀取檔案屬性失敗時丟出錯誤
    func modificationDate(of url: URL) throws -> Date? {
        guard FileManager.default.fileExists(atPath: url.path) else {
            return nil
        }
        let attributes = try FileManager.default.attributesOfItem(atPath: url.path)
        return attributes[.modificationDate] as? Date
    }

    /// 刪除一筆商品類別
    ///
    /// - Parameter container: SwiftData 的容器
    /// - Throws: 讀取或儲存失敗時丟出錯誤
    func removeOneCategory(from container: ModelContainer) throws {
        let context = ModelContext(container)
        let category = try #require(try context.fetch(FetchDescriptor<CategoryRecord>()).first)
        context.delete(category)
        try context.save()
    }
}
