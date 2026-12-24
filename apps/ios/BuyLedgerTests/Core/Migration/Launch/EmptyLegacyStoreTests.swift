//
//  EmptyLegacyStoreTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/24.
//

import BuyLedgerShared
import Foundation
import Testing

@testable import BuyLedger

/// SwiftData 沒有訂單而共用資料庫有時，由使用者決定還原或維持空白的單元測試
struct EmptyLegacyStoreTests {

    // MARK: - Properties

    /// 共用資料庫裡的訂單編號
    private let orderIDs = (1...12).map { String(format: "A%04d", $0) }

    /// 第一筆訂單的照片
    private let photo = Data([1, 2, 3])

    // spectra-scenario: shadow-dual-write / The SwiftData store was quarantined
    // spectra-scenario: shadow-dual-write / The marker is missing
    /// 驗證啟動時顯示兩邊的筆數與可以選的動作，選擇之前不匯入，也不改變任何一邊
    ///
    /// - Parameter hasCompletionMarker: 共用資料庫是否有匯入完成的標記
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test(arguments: [true, false])
    func perform_SwiftData沒有訂單_顯示筆數而不改變資料(hasCompletionMarker: Bool) async throws {
        // Given
        let device = try await makeDeviceWithoutLegacyRecords()
        if !hasCompletionMarker {
            try device.setSharedMeta("importCompletedAt", to: nil)
        }
        let stateFileData = device.stateFileData
        let filePaths = try device.filePaths()

        // When
        let launch = await device.launch(device.makeAssembly())

        // Then
        let reason = LaunchBlockReason.legacyStoreEmpty(canRestore: hasCompletionMarker)
        #expect(
            launch.status.gate == .blocked(
                LaunchBlock(reason: reason, legacyOrderCount: 0, sharedOrderCount: 12)
            )
        )
        #expect(launch.gates.count == 2)
        #expect(
            reason.resolutions == (
                hasCompletionMarker ? [.restoreFromSharedStore, .continueEmpty] : [.continueEmpty]
            )
        )
        #expect(launch.operations.coordinator.permission == .primaryOnly)
        #expect(device.stateFileData == stateFileData)
        #expect(try device.filePaths() == filePaths)
        #expect(try device.legacyPhotos().isEmpty)
        #expect(try await launch.sharedStatus().orderCount == 12)
        #expect(device.allSummaries.count == 1)
        try await launch.terminate()
        try device.remove()
    }

    /// 驗證選擇還原後先寫冷備份，SwiftData 填回訂單、照片與主檔，仍以 SwiftData 為主
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test
    func perform_選擇還原_填回全部資料並以SwiftData為主() async throws {
        // Given
        let device = try await makeDeviceWithoutLegacyRecords()
        let launch = await device.launch(
            device.makeAssembly(at: MigrationTestDevice.landingTime)
        )

        // When
        let mode = await launch.perform(makeRequest(.restoreFromSharedStore))

        // Then
        let landedAt = try #require(device.state?.landedAt)
        #expect(launch.gates.suffix(2) == [.preparing, .ready])
        #expect(mode == .imported)
        #expect(try device.legacyPhotos() == expectedPhotos)
        #expect(try await launch.sharedStatus().orderCount == 12)
        #expect(try await device.legacyChecksum() == launch.sharedChecksum())
        #expect(device.state?.primaryStore == .swiftData)
        #expect(device.state?.hasUnlandedSharedData == false)
        #expect(device.state?.switchedAt == EpochMilliseconds(MigrationTestDevice.landingTime))
        #expect(landedAt > EpochMilliseconds(MigrationTestDevice.landingTime))
        #expect(try device.landingBackupNames() == ["landing-20261225T093015123Z"])
        #expect(try device.movedAsideDirectoryNames() == [])
        #expect(launch.operations.coordinator.permission == .shadow)
        // 13 筆是 12 筆訂單與 1 個類別
        #expect(device.landingSummaries.map(\.counts.insertedCount) == [13])
        try await launch.terminate()
        try device.remove()
    }

    // spectra-scenario: shadow-dual-write / The user restores the orders
    /// 驗證還原途中終止時，下次啟動不用再選就接著填完，不會把只有六筆的 SwiftData 當成完整的
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test
    func perform_還原到第六筆時終止_下次啟動接著完成() async throws {
        // Given
        let device = try await makeDeviceWithoutLegacyRecords()
        let interruptedLaunch = await device.launch(
            device.makeAssembly(
                at: MigrationTestDevice.landingTime,
                database: OrderWriteRecordingDatabase(device.makeDatabase(), failingWrite: 1)
            )
        )
        _ = await interruptedLaunch.perform(makeRequest(.restoreFromSharedStore))
        let interruptedStore = device.state?.primaryStore
        try await interruptedLaunch.terminate()
        // 訂單在同一次寫入新增，不會只寫一部分，所以直接放進前六筆
        try device.insert(orderIDs.prefix(6).map { MigrationTestDevice.makeOrderRecord(id: $0) })

        // When
        let launch = await device.launch(
            device.makeAssembly(at: MigrationTestDevice.landingTime.addingTimeInterval(60))
        )

        // Then
        #expect(interruptedStore == .shared)
        #expect(launch.gates == [.checking, .preparing, .ready])
        #expect(try device.legacyPhotos() == expectedPhotos)
        #expect(try await launch.sharedStatus().orderCount == 12)
        #expect(try await device.legacyChecksum() == launch.sharedChecksum())
        #expect(device.state?.primaryStore == .swiftData)
        #expect(try device.landingBackupNames() == ["landing-20261225T093015123Z"])
        #expect(try device.movedAsideDirectoryNames() == [])
        try await launch.terminate()
        try device.remove()
    }

    /// 驗證裝置時間早於上次寫回的時間時，還原途中終止後仍然知道共用資料庫有還沒寫回的資料
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test
    func perform_裝置時間早於上次寫回_還原記下的時間仍較晚() async throws {
        // Given
        let device = try await makeDeviceWithoutLegacyRecords()
        let landedAt = EpochMilliseconds(
            MigrationTestDevice.landingTime.addingTimeInterval(86_400)
        )
        let previousLaunch = device.makeAssembly().makeOperations()
        try previousLaunch.stateStore.recordLanding(at: landedAt)
        try await previousLaunch.ledger.environment.object.close()
        try device.setSharedMeta("landedAt", to: "\(landedAt.value)")

        // When
        let launch = await device.launch(
            device.makeAssembly(at: MigrationTestDevice.landingTime)
        )
        _ = await launch.perform(makeRequest(.restoreFromSharedStore))

        // Then
        #expect(launch.status.gate == .ready)
        #expect(device.state?.switchedAt == EpochMilliseconds(landedAt.value + 1))
        #expect(device.state?.landedAt == EpochMilliseconds(landedAt.value + 2))
        try await launch.terminate()
        try device.remove()
    }

    /// 驗證記不下要還原時不改變任何一邊，維持同一個畫面並說明沒有做成
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test
    func perform_狀態檔寫不進去_還原沒有開始() async throws {
        // Given
        let device = try await makeDeviceWithoutLegacyRecords()
        let launch = await device.launch(device.makeAssembly())
        let root = device.locations.rootDirectory
        try MigrationStateStoreTestSupport.setPermissions(0o555, at: root)

        // When
        _ = await launch.perform(makeRequest(.restoreFromSharedStore))

        // Then
        try MigrationStateStoreTestSupport.setPermissions(0o755, at: root)
        #expect(launch.status.gate == .blocked(failedBlock))
        #expect(device.state?.primaryStore == .swiftData)
        #expect(try device.legacyPhotos().isEmpty)
        #expect(try await launch.sharedStatus().orderCount == 12)
        try await launch.terminate()
        try device.remove()
    }

    // spectra-scenario: shadow-dual-write / The user continues empty
    /// 驗證選擇維持空白後就地清空共用資料庫，兩邊都沒有訂單，之後的寫入會重做
    ///
    /// - Parameter hasCompletionMarker: 共用資料庫是否有匯入完成的標記
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test(arguments: [true, false])
    func perform_選擇維持空白_兩邊都沒有訂單(hasCompletionMarker: Bool) async throws {
        // Given
        let device = try await makeDeviceWithoutLegacyRecords()
        if !hasCompletionMarker {
            try device.setSharedMeta("importCompletedAt", to: nil)
        }
        let launch = await device.launch(device.makeAssembly())

        // When
        let mode = await launch.perform(
            makeRequest(.continueEmpty, canRestore: hasCompletionMarker)
        )

        // Then
        let status = try await launch.sharedStatus()
        #expect(launch.gates.suffix(2) == [.preparing, .ready])
        #expect(mode == .imported)
        #expect(status.importCompletedAt != nil)
        #expect(status.orderCount == 0)
        #expect(try device.legacyPhotos().isEmpty)
        #expect(try await device.legacyChecksum() == launch.sharedChecksum())
        #expect(try device.movedAsideDirectoryNames() == [])
        #expect(launch.operations.coordinator.permission == .shadow)
        #expect(device.state?.unfinishedImportCount == 0)
        try await launch.terminate()
        try device.remove()
    }

    // spectra-scenario: shadow-dual-write / The user continues empty
    /// 驗證空間不夠而不能維持空白時說明需要多少空間，共用資料庫的訂單都還在，重試回到原本的選擇
    ///
    /// - Parameter hasCompletionMarker: 共用資料庫是否有匯入完成的標記
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test(arguments: [true, false])
    func perform_維持空白而空間不夠_說明需要的空間並保留訂單(
        hasCompletionMarker: Bool
    ) async throws {
        // Given
        let device = try await makeDeviceWithoutLegacyRecords()
        if !hasCompletionMarker {
            try device.setSharedMeta("importCompletedAt", to: nil)
        }
        let launch = await device.launch(device.makeAssembly(availableCapacity: 1_000))

        // When
        _ = await launch.perform(
            makeRequest(.continueEmpty, canRestore: hasCompletionMarker)
        )

        // Then
        guard case .blocked(let block) = launch.status.gate,
              case .insufficientSpace(let requiredByteCount) = block.reason else {
            Issue.record("阻擋原因不是空間不足：\(String(describing: launch.blockReason))")
            return
        }
        #expect(requiredByteCount > 1_000)
        #expect(block.legacyOrderCount == 0)
        #expect(block.sharedOrderCount == 12)
        #expect(!block.hasFailedResolution)
        _ = await launch.perform(.resolveBlock(.retry, reason: block.reason))
        #expect(launch.blockReason == .legacyStoreEmpty(canRestore: hasCompletionMarker))
        #expect(try await launch.sharedStatus().orderCount == 12)
        try await launch.terminate()
        try device.remove()
    }

    // spectra-scenario: shadow-dual-write / Opening the shared database keeps terminating the app
    /// 驗證開啟共用資料庫時連續終止，而 SwiftData 只有之後新增的訂單時，重新檢查會移開保留而不清空
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test
    func perform_連續終止後新增訂單再重新檢查_原本的訂單留在移開的目錄() async throws {
        // Given
        let device = try await makeDeviceWithoutLegacyRecords()
        let stateStore = MigrationStateStore(
            directory: device.locations.rootDirectory,
            writerBuild: "2.7.0 (1)"
        )
        for _ in 1...3 {
            try stateStore.recordUnfinishedLaunch()
        }
        let suspendedLaunch = await device.launch(device.makeAssembly())
        try device.insert([MigrationTestDevice.makeOrderRecord(id: "B0001")])

        // When
        let recheckedMode = await suspendedLaunch.perform(.recheck)
        let orderCountAfterRecheck = try await suspendedLaunch.sharedStatus().orderCount
        try await suspendedLaunch.terminate()
        let launch = await device.launch(
            device.makeAssembly(at: MigrationTestDevice.landingTime)
        )
        let mode = await launch.perform(.importLegacyStore)

        // Then
        #expect(suspendedLaunch.gates == [.checking, .ready])
        #expect(recheckedMode == .needsAttention(.moveAsideUnfinished))
        #expect(orderCountAfterRecheck == 12)
        #expect(mode == .imported)
        #expect(try await launch.sharedStatus().orderCount == 1)
        let retiredName = try #require(try device.movedAsideDirectoryNames().first)
        let retiredOrderIDs = try SQLiteTestDatabase.firstColumnValues(
            of: "SELECT id FROM LedgerOrder ORDER BY id",
            at: device.locations.rootDirectory.appending(path: "\(retiredName)/BuyLedger-shared.db")
        )
        #expect(retiredOrderIDs == orderIDs)
        #expect(launch.operations.stateStore.sequences?.keepsLedgerOnRebuild == false)
        try await launch.terminate()
        try device.remove()
    }

    /// 驗證讀不到 SwiftData 的筆數時不當成沒有訂單，照常顯示主內容
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test
    func perform_讀不到SwiftData的筆數_不阻擋主內容() async throws {
        // Given
        let device = try await makeDeviceWithoutLegacyRecords()
        let database = LegacyDatabaseSpy(device.makeDatabase(), failingFromRead: 1)

        // When
        let launch = await device.launch(device.makeAssembly(database: database))

        // Then
        #expect(launch.status.gate == .ready)
        #expect(try await launch.sharedStatus().orderCount == 12)
        try await launch.terminate()
        try device.remove()
    }
}

// MARK: - Private Method

private extension EmptyLegacyStoreTests {

    /// 還原之後每筆訂單的照片
    var expectedPhotos: [String: [Data]] {
        var photos = Dictionary(uniqueKeysWithValues: orderIDs.map { ($0, [Data]()) })
        photos["A0001"] = [photo]
        return photos
    }

    /// 動作沒有做成時的阻擋畫面
    var failedBlock: LaunchBlock {
        LaunchBlock(
            reason: .legacyStoreEmpty(canRestore: true),
            legacyOrderCount: 0,
            sharedOrderCount: 12,
            hasFailedResolution: true
        )
    }

    /// 建立匯入過 12 筆訂單與一個類別，之後 SwiftData 換成空資料庫的裝置
    ///
    /// - Returns: 只有共用資料庫有資料的裝置
    /// - Throws: 建立裝置或讀寫任何一個資料庫失敗時丟出錯誤
    func makeDeviceWithoutLegacyRecords() async throws -> MigrationTestDevice {
        let device = try MigrationTestDevice(
            inserting: [CategoryRecord(name: "Snacks")] + orderIDs.map { id in
                MigrationTestDevice.makeOrderRecord(id: id, photos: id == "A0001" ? [photo] : [])
            }
        )
        try await device.launchAfterImport().terminate()
        try device.removeLegacyRecords(of: OrderRecord.self)
        try device.removeLegacyRecords(of: CategoryRecord.self)
        return device
    }

    /// 建立使用者在這個畫面選擇動作的請求
    ///
    /// - Parameters:
    ///   - resolution: 選擇的動作
    ///   - canRestore: 畫面顯示的原因是否可以還原
    /// - Returns: 交給引擎的請求
    func makeRequest(
        _ resolution: LaunchResolution,
        canRestore: Bool = true
    ) -> MigrationRequest {
        .resolveBlock(resolution, reason: .legacyStoreEmpty(canRestore: canRestore))
    }
}
