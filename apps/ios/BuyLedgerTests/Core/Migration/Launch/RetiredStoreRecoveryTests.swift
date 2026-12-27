//
//  RetiredStoreRecoveryTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerShared
import Foundation
import Testing

@testable import BuyLedger

/// SwiftData 退役之後移開了共用資料庫，由使用者選擇從空白開始或再匯入一次的單元測試，使用真正的兩個資料庫與狀態檔
struct RetiredStoreRecoveryTests {

    // MARK: - Properties

    /// SwiftData 的訂單
    private let orderIDs = ["A0001", "A0002"]

    /// 第一筆訂單的照片
    private let photo = Data([1, 2, 3])

    /// 選擇動作的時間，在移開共用資料庫之後
    private let resolutionTime = MigrationTestDevice.nextDayTime.addingTimeInterval(3_600)

    // spectra-scenario: primary-store-switch / A retired device without a primary shared database
    /// 驗證移開之後每次啟動都顯示復原畫面與資料截止的時間，不開啟也不匯入 SwiftData，不改變任何檔案
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test
    func perform_退役而共用資料庫已經移開_只顯示復原畫面() async throws {
        // Given
        let device = try await makeRetiredDevice()
        let stateFileData = device.stateFileData
        let filePaths = try device.filePaths()

        // When
        let launch = await device.launch(at: resolutionTime)
        _ = await launch.perform(.cleanUpAfterLaunch)

        // Then
        let block = LaunchBlock(
            reason: .legacyStoreRetired,
            legacyStore: .retired(
                dataThrough: EpochMilliseconds(MigrationTestDevice.switchTime),
                isStored: true
            ),
            sharedOrderCount: 0
        )
        #expect(launch.gates == [.checking, .blocked(block)])
        #expect(block.resolutions == [.startEmpty, .importRetiredStore])
        #expect(device.stateFileData == stateFileData)
        #expect(try device.filePaths() == filePaths)
        #expect(try movedPhotoExists(on: device))
        #expect(device.summaries.count == 1)
        #expect(device.legacyStoreOpenings.last == 0)
        try await launch.terminate()
        try device.remove()
    }

    // spectra-scenario: primary-store-switch / Starting with an empty ledger
    /// 驗證選擇從空白開始之後顯示空的帳本，退役的資料日期不變；移開的目錄與照片、SwiftData 都保留
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test
    func perform_選擇從空白開始_顯示空的帳本並保留舊資料() async throws {
        // Given
        let device = try await makeRetiredDevice()
        let checksum = try await device.legacyChecksum()
        let movedNames = try device.movedAsideDirectoryNames()
        let launch = await device.launch(at: resolutionTime)

        // When
        let mode = await launch.perform(.resolveBlock(.startEmpty, reason: .legacyStoreRetired))
        _ = await launch.perform(.cleanUpAfterLaunch)

        // Then
        let status = try await launch.sharedStatus()
        #expect(launch.gates.suffix(2) == [.preparing, .ready])
        #expect(mode == .sharedPrimary)
        #expect(device.state?.primaryStore == .shared)
        #expect(device.state?.switchedAt == EpochMilliseconds(resolutionTime))
        #expect(device.state?.retirement == renewedRetirement)
        #expect(status.isEmpty)
        #expect(status.startedEmptyAt == EpochMilliseconds(resolutionTime))
        #expect(status.importCompletedAt == nil)
        #expect(status.switchedAt == EpochMilliseconds(resolutionTime))
        #expect(status.retirement == renewedRetirement)
        #expect(try device.movedAsideDirectoryNames() == movedNames)
        #expect(try movedPhotoExists(on: device))
        #expect(device.summaries.count == 1)
        #expect(try await device.legacyChecksum() == checksum)
        #expect(device.legacyStoreOpenings.last == 0)
        try await launch.terminate()

        let nextLaunch = await device.launch(at: resolutionTime.addingTimeInterval(60))
        #expect(nextLaunch.gates == [.checking, .ready])
        #expect(device.legacyStoreOpenings.last == 0)
        try await nextLaunch.terminate()
        try device.remove()
    }

    // spectra-scenario: primary-store-switch / Importing the legacy store again
    /// 驗證選擇再匯入一次之後先寫冷備份，訂單與照片都在共用資料庫，再次退役而且資料日期不變；SwiftData 只開啟一次
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test
    func perform_選擇再匯入一次_備份後匯入並再次退役() async throws {
        // Given
        let device = try await makeRetiredDevice()
        let checksum = try await device.legacyChecksum()
        let movedNames = try device.movedAsideDirectoryNames()
        let backupName = "landing-20261225T103015123Z"
        let launch = await device.launch(at: resolutionTime)

        // When
        let mode = await launch.perform(
            .resolveBlock(.importRetiredStore, reason: .legacyStoreRetired)
        )

        // Then
        #expect(launch.gates.suffix(2) == [.preparing, .ready])
        #expect(mode == .sharedPrimary)
        #expect(device.state?.primaryStore == .shared)
        #expect(device.state?.retirement == renewedRetirement)
        #expect(try await launch.sharedStatus().retirement == renewedRetirement)
        #expect(try await launch.orders.fetchOrders().map(\.id).sorted() == orderIDs)
        #expect(try await launch.orders.fetchOrderPhotos("A0001") == [photo])
        #expect(try await launch.sharedChecksum() == checksum)
        #expect(try await device.legacyChecksum() == checksum)
        #expect(try device.landingBackupNames() == [backupName])
        #expect(try device.backupPhotos(named: backupName) == device.legacyPhotos())
        #expect(try device.movedAsideDirectoryNames() == movedNames)
        #expect(device.summaries.map(\.outcome) == [.completed, .completed])
        #expect(device.legacyStoreOpenings.last == 1)
        try await launch.terminate()
        try device.remove()
    }

    // spectra-scenario: primary-store-switch / Importing again is interrupted
    /// 驗證選了動作之後不論在哪一步終止，下次啟動都能顯示主內容或再選一次，SwiftData 與移開的資料都不變
    ///
    /// - Parameter stop: 在哪一步之後終止
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test(arguments: RetiredStoreStop.allCases)
    func perform_選了動作之後終止_下次啟動可以做完(stop: RetiredStoreStop) async throws {
        // Given
        let device = try await makeRetiredDevice()
        let checksum = try await device.legacyChecksum()
        try await stop.interruptResolution(on: device, at: resolutionTime)
        let interruptedState = device.state

        // When
        let launch = await device.launch(at: resolutionTime.addingTimeInterval(60))
        let blockReason = launch.blockReason
        if blockReason != nil {
            _ = await launch.perform(
                .resolveBlock(stop.resolution, reason: .legacyStoreRetired)
            )
        }

        // Then
        let isEmptyExpected = stop.resolution == .startEmpty
        let status = try await launch.sharedStatus()
        let retirement = try #require(device.state?.retirement)
        #expect(interruptedState?.primaryStore == (stop.isStateRewritten ? .shared : .swiftData))
        #expect(blockReason == (stop.isStateRewritten ? nil : .legacyStoreRetired))
        #expect(launch.status.gate == .ready)
        #expect(device.state?.primaryStore == .shared)
        #expect(retirement.dataThrough == EpochMilliseconds(MigrationTestDevice.switchTime))
        #expect(status.retirement == retirement)
        #expect(status.switchedAt == device.state?.switchedAt)
        #expect(status.orderCount == (isEmptyExpected ? 0 : orderIDs.count))
        #expect(device.summaries.count == stop.importCount)
        #expect(try device.movedAsideDirectoryNames().count == stop.movedAsideCount)
        #expect(try movedPhotoExists(on: device))
        #expect(try await device.legacyChecksum() == checksum)
        if !isEmptyExpected {
            #expect(try await launch.sharedChecksum() == checksum)
            #expect(try !device.landingBackupNames().isEmpty)
        }
        try await launch.terminate()
        try device.remove()
    }

    /// 驗證再匯入完成之後新增過訂單、狀態檔又遺失時，再選一次匯入不清空那些訂單：移開保留，再重新匯入
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test
    func perform_再匯入之後新增過訂單而狀態檔遺失_移開保留再匯入() async throws {
        // Given
        let device = try await makeRetiredDevice()
        let checksum = try await device.legacyChecksum()
        // 共用資料庫沒有記下切換，狀態檔遺失之後才會判斷成仍然退役
        try device.rejectSharedMeta("primarySwitchedAt")
        let importedLaunch = await device.launch(at: resolutionTime)
        _ = await importedLaunch.perform(
            .resolveBlock(.importRetiredStore, reason: .legacyStoreRetired)
        )
        try #require(importedLaunch.status.gate == .ready)
        try await importedLaunch.orders.putOrder(.fixture(id: "B0001"))
        try await importedLaunch.terminate()
        try device.acceptSharedMeta("primarySwitchedAt")
        try FileManager.default.removeItem(
            at: MigrationStateStoreTestSupport.stateFileURL(in: device.locations.rootDirectory)
        )
        let launch = await device.launch(at: resolutionTime.addingTimeInterval(60))
        let blockReason = launch.blockReason

        // When
        _ = await launch.perform(
            .resolveBlock(.importRetiredStore, reason: .legacyStoreRetired)
        )

        // Then
        let movedNames = try device.movedAsideDirectoryNames()
        let movedName = try #require(movedNames.last)
        let movedOrderIDs = try SQLiteTestDatabase.firstColumnValues(
            of: "SELECT id FROM LedgerOrder ORDER BY id",
            at: device.locations.rootDirectory
                .appending(path: movedName)
                .appending(path: device.sharedDatabaseURL.lastPathComponent)
        )
        #expect(blockReason == .legacyStoreRetired)
        #expect(launch.status.gate == .ready)
        #expect(movedNames.count == 2)
        #expect(movedOrderIDs == orderIDs + ["B0001"])
        #expect(try await launch.orders.fetchOrders().map(\.id).sorted() == orderIDs)
        #expect(
            device.state?.retirement?.dataThrough
                == EpochMilliseconds(MigrationTestDevice.switchTime)
        )
        #expect(try await launch.sharedChecksum() == checksum)
        #expect(try await device.legacyChecksum() == checksum)
        try await launch.terminate()
        try device.remove()
    }

    /// 驗證停止寫回時 SwiftData 已經落後，之後移開共用資料庫並從空白開始時，不再記下同一件事
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test
    func perform_停止寫回時已經落後而從空白開始_只記下一筆問題() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        try await device.switchToSharedStore()
        let leftover = WriteBackLeftover(
            sequences: MigrationSequences(writeIntent: 9, secondaryApplied: 8)
        )
        try leftover.apply(to: device)
        try await device.launchNextDay().terminate()
        try SharedStoreDamage.freePageCountChanged.apply(to: device)
        let launch = await device.launch(at: resolutionTime)
        _ = await launch.perform(
            .resolveBlock(.moveSharedLedgerAside, reason: .sharedUnavailable(.damaged))
        )

        // When
        let mode = await launch.perform(.resolveBlock(.startEmpty, reason: .legacyStoreRetired))

        // Then
        let retirement = LegacyStoreRetirement(
            writeBackStoppedAt: EpochMilliseconds(MigrationTestDevice.nextDayTime),
            retiredAt: EpochMilliseconds(resolutionTime),
            dataThrough: EpochMilliseconds(leftover.lastMatchedAt)
        )
        let status = try await launch.sharedStatus()
        #expect(mode == .sharedPrimary)
        #expect(device.state?.retirement == retirement)
        #expect(status.retirement == retirement)
        #expect(
            status.issues == [
                MigrationIssue(
                    .legacyStoreBehind,
                    detail: LegacyStoreLag.writeBackBehind.rawValue
                ),
            ]
        )
        try await launch.terminate()
        try device.remove()
    }

    /// 驗證空間不夠寫冷備份與匯入時不改變任何檔案，說明需要的空間，重試回到復原畫面
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test
    func perform_再匯入而空間不夠_不改變檔案並可以回到復原畫面() async throws {
        // Given
        let device = try await makeRetiredDevice()
        let stateFileData = device.stateFileData
        let filePaths = try device.filePaths()
        let launch = await device.launch(at: resolutionTime, availableCapacity: 1_000)

        // When
        _ = await launch.perform(
            .resolveBlock(.importRetiredStore, reason: .legacyStoreRetired)
        )
        let reason = try #require(launch.blockReason)
        _ = await launch.perform(.resolveBlock(.retry, reason: reason))

        // Then
        guard case .insufficientSpace(let requiredByteCount) = reason else {
            Issue.record("阻擋原因不是空間不足：\(reason)")
            return
        }
        #expect(requiredByteCount > 1_000)
        #expect(launch.blockReason == .legacyStoreRetired)
        #expect(device.stateFileData == stateFileData)
        #expect(try device.filePaths() == filePaths)
        #expect(device.legacyStoreOpenings.last == 0)
        try await launch.terminate()
        try device.remove()
    }

    /// 驗證冷備份寫不出來或 SwiftData 打不開時不匯入，維持復原畫面並說明沒有做成，仍然可以從空白開始
    ///
    /// - Parameter isBackupWritable: 冷備份是否寫得出來；寫得出來時改由 SwiftData 打不開
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test(arguments: [true, false])
    func perform_再匯入沒有做成_維持復原畫面並可以從空白開始(
        isBackupWritable: Bool
    ) async throws {
        // Given
        let device = try await makeRetiredDevice()
        let checksum = try await device.legacyChecksum()
        let backupsDirectory = device.locations.backupsDirectory
        if !isBackupWritable {
            try MigrationStateStoreTestSupport.setPermissions(0o555, at: backupsDirectory)
        }
        let launch = await device.launch(at: resolutionTime, isLegacyStoreAvailable: false)

        // When
        _ = await launch.perform(
            .resolveBlock(.importRetiredStore, reason: .legacyStoreRetired)
        )
        let failedGate = launch.status.gate
        _ = await launch.perform(.resolveBlock(.startEmpty, reason: .legacyStoreRetired))

        // Then
        try MigrationStateStoreTestSupport.setPermissions(0o755, at: backupsDirectory)
        guard case .blocked(let block) = failedGate else {
            Issue.record("再匯入失敗之後沒有阻擋")
            return
        }
        #expect(block.reason == .legacyStoreRetired)
        #expect(block.hasFailedResolution)
        #expect(launch.status.gate == .ready)
        #expect(device.summaries.count == 1)
        #expect(try await launch.sharedStatus().isEmpty)
        #expect(device.legacyStoreOpenings.last == (isBackupWritable ? 1 : 0))
        #expect(try await device.legacyChecksum() == checksum)
        try await launch.terminate()
        try device.remove()
    }

    // spectra-scenario: primary-store-switch / The legacy store file no longer exists
    /// 驗證 SwiftData 的檔案已經不在時不提供再匯入，仍然可以從空白開始
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test
    func perform_退役而沒有SwiftData的檔案_只能從空白開始() async throws {
        // Given
        let device = try await makeRetiredDevice()
        try device.removeLegacyStoreFiles()
        let launch = await device.launch(at: resolutionTime)
        let gate = launch.status.gate

        // When
        _ = await launch.perform(.resolveBlock(.startEmpty, reason: .legacyStoreRetired))

        // Then
        guard case .blocked(let block) = gate else {
            Issue.record("沒有顯示復原畫面")
            return
        }
        #expect(block.resolutions == [.startEmpty])
        #expect(launch.status.gate == .ready)
        #expect(!device.hasLegacyStoreFile)
        #expect(device.legacyStoreOpenings.last == 0)
        try await launch.terminate()
        try device.remove()
    }

    // spectra-scenario: primary-store-switch / Two windows offer different actions
    /// 驗證共用資料庫移開之後，另一個視窗對之前的原因所做的選擇不會執行
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test(.timeLimit(.hangLimit))
    func send_原因已經改變_之前的選擇不執行() async throws {
        // Given
        let device = try await makeRetiredDevice()
        let assembly = device.makeAssembly(at: resolutionTime)
        let environment = KotlinReference(assembly.environment)
        let runtime = assembly.makeRuntime()
        _ = runtime.service.prepare()
        await runtime.service.waitUntilIdle()
        let stateFileData = device.stateFileData

        // When
        runtime.service.send(
            .resolveBlock(.moveSharedLedgerAside, reason: .sharedUnavailable(.unreadable))
        )
        await runtime.service.waitUntilIdle()

        // Then
        var statuses = runtime.service.statuses().makeAsyncIterator()
        guard case .blocked(let block)? = await statuses.next()?.gate else {
            Issue.record("沒有停在復原畫面")
            return
        }
        #expect(block.reason == .legacyStoreRetired)
        #expect(!block.hasFailedResolution)
        #expect(device.stateFileData == stateFileData)
        #expect(try device.movedAsideDirectoryNames().count == 1)
        try await environment.object.close()
        try device.remove()
    }
}

// MARK: - Private Method

private extension RetiredStoreRecoveryTests {

    /// 選了動作之後的退役紀錄：資料日期與停止寫回的時間不變，退役的時間和這次切換相同
    var renewedRetirement: LegacyStoreRetirement {
        LegacyStoreRetirement(
            writeBackStoppedAt: EpochMilliseconds(MigrationTestDevice.switchTime),
            retiredAt: EpochMilliseconds(resolutionTime),
            dataThrough: EpochMilliseconds(MigrationTestDevice.switchTime)
        )
    }

    /// 建立已經退役、共用資料庫打不開而移開保留的裝置
    ///
    /// - Returns: 沒有啟動中的裝置，SwiftData 有兩筆訂單、一張照片與幣別快取
    /// - Throws: 建立裝置或讀寫任何一個資料庫失敗時丟出錯誤
    func makeRetiredDevice() async throws -> MigrationTestDevice {
        let device = try MigrationTestDevice(
            inserting: orderIDs.map { id in
                MigrationTestDevice.makeOrderRecord(id: id, photos: id == "A0001" ? [photo] : [])
            }
        )
        try device.insert(
            [CurrencyMetadataRecord(code: "TWD", lastUpdated: MigrationTestDevice.launchTime)]
        )
        try await device.switchToSharedStore()
        try SharedStoreDamage.fileTruncated.apply(to: device)
        let launch = await device.launchNextDay()
        _ = await launch.perform(
            .resolveBlock(.moveSharedLedgerAside, reason: .sharedUnavailable(.unreadable))
        )
        try #require(launch.blockReason == .legacyStoreRetired)
        try await launch.terminate()
        return device
    }

    /// 移開的目錄裡是否還有第一筆訂單的照片檔
    ///
    /// - Parameter device: 執行的裝置
    /// - Returns: 檔案是否存在
    /// - Throws: 沒有移開的目錄時由 `#require` 丟出，讀取目錄失敗時丟出錯誤
    func movedPhotoExists(on device: MigrationTestDevice) throws -> Bool {
        let movedName = try #require(try device.movedAsideDirectoryNames().first)
        return FileManager.default.fileExists(
            atPath: device.locations.rootDirectory
                .appending(path: movedName)
                .appending(path: device.locations.photosDirectory.lastPathComponent)
                .appending(path: photo.sha256)
                .path
        )
    }
}
