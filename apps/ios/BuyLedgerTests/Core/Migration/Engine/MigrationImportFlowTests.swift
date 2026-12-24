//
//  MigrationImportFlowTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/24.
//

import BuyLedgerSharedMigration
import ComposableArchitecture
import Foundation
import SwiftData
import Testing

@testable import BuyLedger

/// 匯入、中斷後重做與重新檢查的單元測試，使用真正的共用資料庫、狀態檔與冷備份
struct MigrationImportFlowTests {

    // spectra-scenario: legacy-store-import / A new device
    // spectra-scenario: legacy-store-import / Writing the original cold backup
    // spectra-scenario: legacy-store-import / A successful import
    /// 驗證第一次啟動先備份再匯入，兩邊筆數相同，而且沒有記錄任何問題
    ///
    /// - Throws: 建立裝置、讀取狀態或刪除目錄失敗時丟出錯誤
    @Test
    func perform_全新裝置匯入_先備份再完成匯入() async throws {
        // Given
        let device = try MigrationTestDevice(
            inserting: [
                CategoryRecord(name: "Snacks"),
                MigrationTestDevice.makeOrderRecord(photos: [Data([1, 2, 3])]),
                MigrationTestDevice.makeOrderRecord(id: "A0002", currency: .jpy),
            ]
        )
        let launch = await device.launch(device.makeAssembly())

        // When
        let mode = await launch.perform(.importLegacyStore)

        // Then
        let status = try #require(await launch.operations.ledger.status())
        #expect(launch.modes == [.notImported, .importing, .imported])
        #expect(mode == .imported)
        #expect(launch.status.report?.ledger.status == status)
        #expect(status.importCompletedAt == EpochMilliseconds(MigrationTestDevice.launchTime))
        #expect(status.shadow.startedAt == EpochMilliseconds(MigrationTestDevice.launchTime))
        #expect(status.lastImportOutcome == .completed)
        #expect(status.recordCounts[.order] == 2)
        #expect(status.recordCounts[.category] == 1)
        #expect(status.issues == [])
        let backups = try device.entryNames(in: device.locations.backupsDirectory)
        #expect(backups == ["original-20261224T093015123Z"])
        #expect(
            device.stateAccess == .established(
                MigrationState(
                    primaryStore: .swiftData,
                    writerBuild: "2.7.0 (1)",
                    hasUnlandedSharedData: false
                )
            )
        )
        try await launch.terminate()
        try device.remove()
    }

    /// 驗證資料只在記憶體時略過冷備份，仍然完成匯入
    ///
    /// - Throws: 建立裝置或刪除目錄失敗時丟出錯誤
    @Test
    func perform_資料只在記憶體_略過備份並完成匯入() async throws {
        // Given
        let device = try MigrationTestDevice(
            inserting: [MigrationTestDevice.makeOrderRecord()],
            isStoredInMemoryOnly: true
        )
        let launch = await device.launch(device.makeAssembly(availableCapacity: nil))

        // When
        let mode = await launch.perform(.importLegacyStore)

        // Then
        #expect(mode == .imported)
        #expect(try device.entryNames(in: device.locations.backupsDirectory).isEmpty)
        try await launch.terminate()
        try device.remove()
    }

    // spectra-scenario: legacy-store-import / The app is terminated during the import
    /// 驗證照片放好之後才中斷的匯入重新做完，照片檔不重寫，也不算一次失敗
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

        // When
        let launch = await device.launch(device.makeAssembly())
        let statusBeforeImport = try #require(await launch.operations.ledger.status())
        let mode = await launch.perform(.importLegacyStore)

        // Then
        #expect(launch.preparedMode == .notImported)
        #expect(statusBeforeImport.consecutiveImportFailures == 0)
        #expect(statusBeforeImport.lastImportOutcome == nil)
        #expect(mode == .imported)
        // 重做期間不清理照片，沒有訂單使用的那一張也還在
        #expect(try photoURLs.map { try modificationDate(of: $0) } == [oldDate, oldDate])
        try await launch.terminate()
        try device.remove()
    }

    /// 驗證匯入完成之後的啟動會清掉沒有訂單使用的舊照片檔，使用中的照片檔不動
    ///
    /// - Throws: 建立裝置、使用共用資料庫、讀寫檔案或刪除目錄失敗時丟出錯誤
    @Test
    func perform_匯入完成後的啟動_清掉沒有使用的舊照片() async throws {
        // Given
        let photo = Data([1, 2, 3])
        let device = try MigrationTestDevice(
            inserting: [MigrationTestDevice.makeOrderRecord(photos: [photo])]
        )
        try await interruptImport(on: device, afterStoring: [photo, Data([9])])
        let firstLaunch = await device.launch(device.makeAssembly())
        #expect(await firstLaunch.perform(.importLegacyStore) == .imported)
        try await firstLaunch.terminate()
        _ = try makePhotosOld(on: device)

        // When
        let secondLaunch = await device.launch(device.makeAssembly())
        let mode = await secondLaunch.perform(.importLegacyStore)

        // Then
        #expect(mode == .imported)
        #expect(try device.entryNames(in: device.locations.photosDirectory) == [photo.sha256])
        try await secondLaunch.terminate()
        try device.remove()
    }

    // spectra-scenario: legacy-store-import / Three failures in a row
    // spectra-scenario: migration-diagnostics / Re-checking after three failures
    /// 驗證連續失敗三次後不再自動匯入，修正資料並重新檢查後完成
    ///
    /// - Throws: 建立裝置、修改資料或刪除目錄失敗時丟出錯誤
    @Test
    func perform_連續失敗三次_重新檢查才再匯入() async throws {
        // Given
        let device = try MigrationTestDevice(
            inserting: [CategoryRecord(name: "Snacks"), CategoryRecord(name: "Snacks")]
        )
        var modes: [MigrationMode] = []
        for _ in 1...3 {
            let launch = await device.launch(device.makeAssembly())
            modes.append(await launch.perform(.importLegacyStore))
            try await launch.terminate()
        }
        let database = LegacyDatabaseSpy(device.makeDatabase())
        let launch = await device.launch(device.makeAssembly(database: database))

        // When
        let automaticMode = await launch.perform(.importLegacyStore)
        let automaticReadCount = database.readCount
        try removeOneCategory(from: device.container)
        let recheckedMode = await launch.perform(.recheck)

        // Then
        let status = try #require(await launch.operations.ledger.status())
        #expect(modes == [.notImported, .notImported, .needsAttention(.repeatedFailures)])
        #expect(launch.preparedMode == .needsAttention(.repeatedFailures))
        #expect(automaticMode == .needsAttention(.repeatedFailures))
        #expect(automaticReadCount == 0)
        #expect(recheckedMode == .imported)
        #expect(status.consecutiveImportFailures == 0)
        try await launch.terminate()
        try device.remove()
    }

    /// 驗證重新檢查時資料仍有問題，失敗次數從零開始重新計算
    ///
    /// - Throws: 建立裝置或刪除目錄失敗時丟出錯誤
    @Test
    func perform_重新檢查仍然失敗_失敗次數重新計算() async throws {
        // Given
        let device = try MigrationTestDevice(
            inserting: [CategoryRecord(name: "Snacks"), CategoryRecord(name: "Snacks")]
        )
        let launch = await device.launch(device.makeAssembly())
        for _ in 1...3 {
            _ = await launch.perform(.importLegacyStore)
        }

        // When
        let mode = await launch.perform(.recheck)

        // Then
        let status = try #require(await launch.operations.ledger.status())
        #expect(mode == .notImported)
        #expect(status.consecutiveImportFailures == 1)
        #expect(status.lastImportOutcome == .anomaliesFound)
        try await launch.terminate()
        try device.remove()
    }

    // spectra-scenario: legacy-store-import / Repeated interruptions stop automatic retries
    /// 驗證連續五次匯入沒有結束就中斷後不再自動匯入，重新檢查後完成並清除次數
    ///
    /// - Throws: 建立裝置、寫入狀態檔或刪除目錄失敗時丟出錯誤
    @Test
    func perform_連續五次匯入中斷_重新檢查才再匯入() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        var modes: [MigrationMode] = []
        for _ in 1...5 {
            let launch = await device.launch(device.makeAssembly())
            modes.append(launch.preparedMode)
            // 只記下開始就結束這次啟動，等同匯入中途被終止
            try launch.operations.stateStore.recordImportStart()
            try await launch.terminate()
        }
        let database = LegacyDatabaseSpy(device.makeDatabase())
        let launch = await device.launch(device.makeAssembly(database: database))

        // When
        let automaticMode = await launch.perform(.importLegacyStore)
        let automaticReadCount = database.readCount
        let recheckedMode = await launch.perform(.recheck)

        // Then
        #expect(modes.allSatisfy { $0 == .notImported })
        #expect(launch.preparedMode == .needsAttention(.repeatedInterruptions))
        #expect(automaticMode == .needsAttention(.repeatedInterruptions))
        #expect(automaticReadCount == 0)
        #expect(recheckedMode == .imported)
        #expect(
            device.stateAccess == .established(
                MigrationState(
                    primaryStore: .swiftData,
                    writerBuild: "2.7.0 (1)",
                    hasUnlandedSharedData: false
                )
            )
        )
        try await launch.terminate()
        try device.remove()
    }

    // spectra-scenario: legacy-store-import / Repeated interruptions stop automatic retries
    /// 驗證讀取 SwiftData 時，狀態檔已經計入這次匯入，結束後移除
    ///
    /// - Throws: 建立裝置或刪除目錄失敗時丟出錯誤
    @Test
    func perform_匯入進行中_狀態檔已計入一次() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        let accessDuringImport = LockIsolated<MigrationStateStore.Access?>(nil)
        let database = LegacyDatabaseSpy(device.makeDatabase()) {
            accessDuringImport.setValue(device.stateAccess)
        }
        let launch = await device.launch(device.makeAssembly(database: database))
        let idleState = MigrationState(
            primaryStore: .swiftData,
            writerBuild: "2.7.0 (1)",
            hasUnlandedSharedData: false
        )

        // When
        let mode = await launch.perform(.importLegacyStore)

        // Then
        var importingState = idleState
        importingState.unfinishedImportCount = 1
        #expect(mode == .imported)
        #expect(accessDuringImport.value == .established(importingState))
        #expect(device.stateAccess == .established(idleState))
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
        let launch = await device.launch(device.makeAssembly())

        // When
        let mode = await launch.perform(.importLegacyStore)

        // Then
        let status = try #require(await launch.operations.ledger.status())
        #expect(mode == .notImported)
        #expect(status.consecutiveImportFailures == 1)
        #expect(
            device.stateAccess == .established(
                MigrationState(
                    primaryStore: .swiftData,
                    writerBuild: "2.7.0 (1)",
                    hasUnlandedSharedData: false
                )
            )
        )
        try await launch.terminate()
        try device.remove()
    }

    // spectra-scenario: legacy-store-import / The backup is interrupted
    /// 驗證上次寫到一半的冷備份在匯入前刪掉，另外寫出完整的原始備份
    ///
    /// - Throws: 建立裝置、建立目錄或刪除目錄失敗時丟出錯誤
    @Test
    func perform_有寫到一半的冷備份_刪掉後重新備份() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        let unfinishedURL = device.locations.backupsDirectory.appending(path: ".partial-1")
        try FileManager.default.createDirectory(
            at: unfinishedURL,
            withIntermediateDirectories: true
        )
        let launch = await device.launch(device.makeAssembly())

        // When
        let mode = await launch.perform(.importLegacyStore)

        // Then
        #expect(mode == .imported)
        #expect(!FileManager.default.fileExists(atPath: unfinishedURL.path))
        let backups = try device.entryNames(in: device.locations.backupsDirectory)
        #expect(backups == ["original-20261224T093015123Z"])
        try await launch.terminate()
        try device.remove()
    }

    // spectra-scenario: legacy-store-import / Saving during an import
    /// 驗證正在寫冷備份時存檔，不等匯入就返回，這筆訂單也在匯入的內容裡
    ///
    /// - Throws: 建立裝置、存檔、讀取狀態或刪除目錄失敗時丟出錯誤
    @Test
    func perform_正在寫冷備份時存檔_不等匯入就返回() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        let backupStarted = Signal()
        let hasSaved = LockIsolated(false)
        let hadSavedDuringBackup = LockIsolated(false)
        let storeFile = try makeStoreFile(on: device) {
            backupStarted.send()
            hadSavedDuringBackup.setValue(waitBriefly { hasSaved.value })
        }
        let launch = await MigrationTestLaunch(
            device.makeAssembly().makeOperations().replacing(storeFile: storeFile)
        )
        let orders = OrderMirror(
            database: device.makeDatabase(),
            mirroring: launch.mirroring,
            makeUUID: { UUID() }
        )

        // When
        async let mode = launch.perform(.importLegacyStore)
        await backupStarted.wait()
        try await orders.service.saveOrder(.fixture(id: "A0002"))
        hasSaved.setValue(true)

        // Then
        #expect(await mode == .imported)
        #expect(hadSavedDuringBackup.value)
        #expect(try await launch.sharedStatus().recordCounts[.order] == 2)
        try await launch.terminate()
        try device.remove()
    }
}

// MARK: - Private Method

private extension MigrationImportFlowTests {

    /// 建立在驗證備份時先執行指定操作的資料庫檔案
    ///
    /// - Parameters:
    ///   - device: 要備份的裝置
    ///   - action: 備份寫好、驗證之前執行的操作
    /// - Returns: 資料庫檔案
    /// - Throws: 裝置的資料只在記憶體時由 `#require` 丟出
    func makeStoreFile(
        on device: MigrationTestDevice,
        beforeVerifying action: @escaping @Sendable () -> Void
    ) throws -> LegacyStoreFile {
        let url = try #require(device.container.configurations.first?.url)
        return LegacyStoreFile(
            url: url,
            backup: MigrationColdBackup(
                storeURL: url,
                directory: device.locations.backupsDirectory,
                now: { MigrationTestDevice.launchTime },
                checkIntegrity: { _ in
                    action()
                    return true
                }
            ),
            readAvailableCapacity: { _ in 1_000_000_000 }
        )
    }

    /// 停住目前的執行緒等條件成立，最多五秒；冷備份是同步的操作，不能用 `await` 等
    ///
    /// - Parameter condition: 要等的條件
    /// - Returns: 結束時條件是否成立
    func waitBriefly(until condition: () -> Bool) -> Bool {
        let deadline = ContinuousClock.now.advanced(by: .seconds(5))
        while !condition(), ContinuousClock.now < deadline {
            Thread.sleep(forTimeInterval: 0.01)
        }
        return condition()
    }

    /// 早於清理期限的修改時間：啟動時間的 8 天前
    var oldDate: Date {
        Date(timeIntervalSince1970: 1_797_413_415)
    }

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
        let launch = await device.launch(device.makeAssembly())
        let session = launch.operations.ledger.makeImportSession()
        let snapshot = try LegacyLedgerSnapshot(context: ModelContext(device.container))
        let converter = LegacyRecordConverter()
        let orders = try snapshot.orders.map { try converter.convert($0) }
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
        try await launch.terminate()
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
