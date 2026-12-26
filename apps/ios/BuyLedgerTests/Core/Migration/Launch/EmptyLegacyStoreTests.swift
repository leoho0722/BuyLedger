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

    /// 驗證以共用資料庫為主的版本選擇還原後直接切換，由對齊填回 SwiftData 的訂單、照片與主檔，也保留幣別清單
    ///
    /// - Parameter unfinishedImportCount: 還原之前沒有結束的匯入次數，5 次時不再自動匯入
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test(arguments: [0, 5])
    func perform_以共用資料庫為主的版本選擇還原_切換後填回全部資料(
        unfinishedImportCount: Int
    ) async throws {
        // Given
        let device = try await makeDeviceWithoutLegacyRecords()
        try device.insert(
            [CurrencyMetadataRecord(code: "TWD", lastUpdated: MigrationTestDevice.launchTime)]
        )
        let stateStore = makeStateStore(of: device)
        for _ in 0..<unfinishedImportCount {
            try stateStore.recordImportStart()
        }
        let launch = await device.launchSharedBuildNextDay()

        // When
        let mode = await launch.perform(makeRequest(.restoreFromSharedStore))

        // Then
        #expect(launch.status.gate == .ready)
        #expect(mode == .sharedPrimary)
        #expect(device.state?.primaryStore == .shared)
        #expect(try device.legacyPhotos() == expectedPhotos)
        #expect(try await launch.sharedStatus().orderCount == 12)
        #expect(try await device.legacyChecksum() == launch.sharedChecksum())
        #expect(device.alignmentSummaries.map(\.outcomeCode) == ["aligned"])
        #expect(try device.alignmentBackupNames().count == 1)
        #expect(launch.operations.coordinator.permission == .shadow)
        #expect(try device.sharedCurrencyCodes() == ["TWD"])
        try await launch.terminate()
        try device.remove()
    }

    /// 驗證幣別清單複製失敗時仍然還原；幣別可以重新下載，訂單不行
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test
    func perform_幣別清單複製失敗_仍然還原全部資料() async throws {
        // Given
        let device = try await makeDeviceWithoutLegacyRecords()
        // 來源沒有幣別時不會寫入，失敗的路徑就走不到
        try device.insert(
            [CurrencyMetadataRecord(code: "TWD", lastUpdated: MigrationTestDevice.launchTime)]
        )
        try device.rejectSharedCurrencies()
        let launch = await device.launchSharedBuildNextDay()

        // When
        let mode = await launch.perform(makeRequest(.restoreFromSharedStore))

        // Then
        #expect(launch.status.gate == .ready)
        #expect(mode == .sharedPrimary)
        #expect(try device.sharedCurrencyCodes() == [])
        #expect(try device.legacyPhotos() == expectedPhotos)
        #expect(try await device.legacyChecksum() == launch.sharedChecksum())
        try await launch.terminate()
        try device.remove()
    }

    /// 驗證以共用資料庫為主的版本還原時填不回 SwiftData，下次啟動不用再選就接著填完
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test
    func perform_以共用資料庫為主的版本還原途中失敗_下次啟動接著完成() async throws {
        // Given
        let device = try await makeDeviceWithoutLegacyRecords()
        let failedLaunch = await device.launchSharedBuildNextDay(
            database: OrderWriteRecordingDatabase(device.makeDatabase(), failingWrite: 1)
        )
        _ = await failedLaunch.perform(makeRequest(.restoreFromSharedStore))
        let permission = failedLaunch.operations.coordinator.permission
        let photosAfterFailure = try device.legacyPhotos()
        try await failedLaunch.terminate()

        // When
        let launch = await device.launchSharedBuild(
            at: MigrationTestDevice.landingTime.addingTimeInterval(60)
        )

        // Then
        #expect(permission == .primaryOnly)
        #expect(photosAfterFailure.isEmpty)
        #expect(launch.status.gate == .ready)
        #expect(launch.preparedMode == .sharedPrimary)
        #expect(launch.operations.coordinator.permission == .shadow)
        #expect(try device.legacyPhotos() == expectedPhotos)
        #expect(try await device.legacyChecksum() == launch.sharedChecksum())
        try await launch.terminate()
        try device.remove()
    }

    // spectra-scenario: shadow-dual-write / Both stores are confirmed equal after a launch that skipped the shared database
    /// 驗證還原之後不再保留共用資料庫，等待重建的共用資料庫就地重新匯入，不會又移開
    ///
    /// - Parameter isRebuildPending: 還原之前共用資料庫是否等待重建
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test(arguments: [true, false])
    func perform_略過檢查之後選擇還原_不再保留共用資料庫(isRebuildPending: Bool) async throws {
        // Given
        let device = try await makeDeviceWithoutLegacyRecords()
        if isRebuildPending {
            try markRebuildPending(on: device)
        }
        try makeStateStore(of: device).recordKeepsLedgerOnRebuild(true)
        let launch = await device.launch(
            device.makeAssembly(at: MigrationTestDevice.landingTime)
        )

        // When
        _ = await launch.perform(makeRequest(.restoreFromSharedStore))
        let isKeptAfterRestoring = launch.operations.stateStore.sequences?.keepsLedgerOnRebuild
        let mode = await launch.perform(.importLegacyStore)

        // Then
        #expect(isKeptAfterRestoring == false)
        #expect(launch.status.gate == .ready)
        #expect(mode == .imported)
        #expect(device.state?.pendingMoveAsideDirectoryName == nil)
        #expect(try device.legacyPhotos() == expectedPhotos)
        #expect(try await device.legacyChecksum() == launch.sharedChecksum())
        #expect(try device.movedAsideDirectoryNames() == [])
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
    /// 驗證選擇維持空白後就地清空共用資料庫，兩邊都沒有訂單，之後的寫入會重做，也不再保留共用資料庫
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
        try makeStateStore(of: device).recordKeepsLedgerOnRebuild(true)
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
        #expect(launch.operations.stateStore.sequences?.keepsLedgerOnRebuild == false)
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
    // spectra-scenario: shadow-dual-write / Orders are added after a launch that skipped the shared database
    // spectra-scenario: legacy-store-import / The only copy of the orders must be rebuilt
    /// 驗證開啟共用資料庫時連續終止，而 SwiftData 只有之後新增的訂單時，重新檢查會移開保留而不清空
    ///
    /// - Parameter retiredCount: 之前已經移開保留的份數
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test(arguments: [0, 3])
    func perform_連續終止後新增訂單再重新檢查_原本的訂單留在移開的目錄(
        retiredCount: Int
    ) async throws {
        // Given
        let device = try await makeDeviceWithoutLegacyRecords()
        if retiredCount > 0 {
            _ = try device.makeMovedAsideDirectories(count: retiredCount)
        }
        let suspendedLaunch = try await launchAfterRepeatedTerminations(of: device)
        try device.insert([MigrationTestDevice.makeOrderRecord(id: "B0001")])

        // When
        let recheckedMode = await suspendedLaunch.perform(.recheck)
        let orderCountAfterRecheck = try await suspendedLaunch.sharedStatus().orderCount
        try await suspendedLaunch.terminate()
        let launch = await device.launch(
            device.makeAssembly(at: MigrationTestDevice.landingTime)
        )
        let isKeptAfterMoving = launch.operations.stateStore.sequences?.keepsLedgerOnRebuild
        let mode = await launch.perform(.importLegacyStore)

        // Then
        #expect(isKeptAfterMoving == false)
        #expect(suspendedLaunch.gates == [.checking, .ready])
        #expect(recheckedMode == .needsAttention(.moveAsideUnfinished))
        #expect(orderCountAfterRecheck == 12)
        #expect(mode == .imported)
        #expect(try await launch.sharedStatus().orderCount == 1)
        let retiredNames = try device.movedAsideDirectoryNames()
        #expect(retiredNames.count == retiredCount + 1)
        let retiredName = try #require(retiredNames.max())
        let retiredOrderIDs = try SQLiteTestDatabase.firstColumnValues(
            of: "SELECT id FROM LedgerOrder ORDER BY id",
            at: device.locations.rootDirectory.appending(path: "\(retiredName)/BuyLedger-shared.db")
        )
        #expect(retiredOrderIDs == orderIDs)
        try await launch.terminate()
        try device.remove()
    }

    // spectra-scenario: shadow-dual-write / Rechecking while SwiftData still has no order
    /// 驗證連續終止後 SwiftData 仍沒有訂單時，重新檢查不移開共用資料庫，下次啟動由使用者選擇
    ///
    /// - Parameter hasCompletionMarker: 有標記時共用資料庫等待重建，沒有時等待第一次匯入
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test(arguments: [true, false])
    func perform_連續終止後仍沒有訂單而重新檢查_下次啟動由使用者選擇(
        hasCompletionMarker: Bool
    ) async throws {
        // Given
        let device = try await makeDeviceWithoutLegacyRecords()
        if hasCompletionMarker {
            try markRebuildPending(on: device)
        } else {
            try device.setSharedMeta("importCompletedAt", to: nil)
        }
        let suspendedLaunch = try await launchAfterRepeatedTerminations(of: device)

        // When
        let recheckedMode = await suspendedLaunch.perform(.recheck)
        let pendingDirectoryName = device.state?.pendingMoveAsideDirectoryName
        try await suspendedLaunch.terminate()
        let launch = await device.launch(device.makeAssembly())

        // Then
        #expect(recheckedMode == .needsAttention(.legacyStoreEmpty))
        #expect(pendingDirectoryName == nil)
        #expect(
            launch.status.gate == .blocked(
                LaunchBlock(
                    reason: .legacyStoreEmpty(canRestore: hasCompletionMarker),
                    legacyOrderCount: 0,
                    sharedOrderCount: 12
                )
            )
        )
        #expect(try device.movedAsideDirectoryNames() == [])
        try await launch.terminate()
        try device.remove()
    }

    // spectra-scenario: shadow-dual-write / Rechecking a damaged shared database while SwiftData has no order
    // spectra-scenario: primary-store-switch / Opening keeps terminating the app and SwiftData has no order
    /// 驗證共用資料庫讀得到但已經毀損，而 SwiftData 沒有訂單時，重新檢查不移開它，下次啟動由使用者選擇；
    /// 以共用資料庫為主時阻擋畫面上的重試也只開啟一次，接著由使用者選擇
    ///
    /// - Parameter buildPrimaryStore: 這個版本要以哪一個資料庫為主
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test(arguments: [MigrationPrimaryStore.swiftData, .shared])
    func perform_毀損而沒有訂單時重新檢查_不移開並由使用者選擇(
        buildPrimaryStore: MigrationPrimaryStore
    ) async throws {
        // Given
        let device = try await makeDeviceWithoutLegacyRecords()
        try SharedStoreDamage.freePageCountChanged.apply(to: device)
        let suspendedLaunch = try await launchAfterRepeatedTerminations(
            of: device,
            buildPrimaryStore: buildPrimaryStore
        )

        // 以共用資料庫為主時停在阻擋畫面，只能重試
        let request = buildPrimaryStore == .shared
            ? MigrationRequest.resolveBlock(
                .retry,
                reason: .switchAborted(.repeatedInterruptions)
            )
            : .recheck

        // When
        let recheckedMode = await suspendedLaunch.perform(request)
        let reasonAfterRequest = suspendedLaunch.blockReason
        let pendingDirectoryName = device.state?.pendingMoveAsideDirectoryName
        try await suspendedLaunch.terminate()
        let launch = await device.launch(
            device.makeAssembly(buildPrimaryStore: buildPrimaryStore)
        )

        // Then
        #expect(recheckedMode == .needsAttention(.legacyStoreEmpty))
        #expect(
            reasonAfterRequest
                == (buildPrimaryStore == .shared ? .legacyStoreEmpty(canRestore: true) : nil)
        )
        #expect(pendingDirectoryName == nil)
        #expect(launch.blockReason == .legacyStoreEmpty(canRestore: true))
        #expect(try await launch.sharedStatus().orderCount == 12)
        #expect(try device.movedAsideDirectoryNames() == [])
        try await launch.terminate()
        try device.remove()
    }

    /// 驗證共用資料庫已經毀損而且沒有訂單時，SwiftData 沒有訂單也可以移開，重新檢查會記下來
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test
    func perform_毀損而兩邊都沒有訂單時重新檢查_記下移開() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [CategoryRecord(name: "Snacks")])
        try await device.launchAfterImport().terminate()
        try SharedStoreDamage.freePageCountChanged.apply(to: device)
        let launch = try await launchAfterRepeatedTerminations(of: device)

        // When
        let mode = await launch.perform(.recheck)

        // Then
        #expect(mode == .needsAttention(.moveAsideUnfinished))
        #expect(device.state?.pendingMoveAsideDirectoryName != nil)
        try await launch.terminate()
        try device.remove()
    }

    /// 驗證共用資料庫已經毀損而讀不到 SwiftData 的筆數時，重新檢查不移開它
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test
    func perform_毀損而讀不到SwiftData的筆數時重新檢查_不移開() async throws {
        // Given
        let device = try await makeDeviceWithoutLegacyRecords()
        try device.insert([MigrationTestDevice.makeOrderRecord(id: "B0001")])
        try SharedStoreDamage.freePageCountChanged.apply(to: device)
        let launch = try await launchAfterRepeatedTerminations(
            of: device,
            database: LegacyDatabaseSpy(device.makeDatabase(), failingFromRead: 1)
        )

        // When
        _ = await launch.perform(.recheck)

        // Then
        #expect(device.state?.pendingMoveAsideDirectoryName == nil)
        #expect(try await launch.sharedStatus().orderCount == 12)
        #expect(try device.movedAsideDirectoryNames() == [])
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

    /// 直接操作裝置上的狀態檔與序號檔
    ///
    /// - Parameter device: 檔案所在的裝置
    /// - Returns: 沒有使用中的啟動時才可以寫入的狀態檔
    func makeStateStore(of device: MigrationTestDevice) -> MigrationStateStore {
        MigrationStateStore(directory: device.locations.rootDirectory, writerBuild: "2.7.0 (1)")
    }

    /// 標記共用資料庫等待重建；標記的內容是匯入完成的時間，匯入過新的一份之後才會失效
    ///
    /// - Parameter device: 共用資料庫所在的裝置
    /// - Throws: 讀寫共用資料庫失敗時丟出錯誤
    func markRebuildPending(on device: MigrationTestDevice) throws {
        try device.setSharedMeta(
            "shadowRebuildPending",
            to: #require(try device.sharedMeta("importCompletedAt"))
        )
    }

    /// 開啟共用資料庫時連續終止三次之後再啟動，這次不會開啟它
    ///
    /// - Parameters:
    ///   - device: 要啟動的裝置
    ///   - buildPrimaryStore: 這個版本要以哪一個資料庫為主
    ///   - database: 取代 SwiftData 資料庫的物件，`nil` 時使用裝置上的資料庫
    /// - Returns: 略過共用資料庫而顯示主內容的啟動
    /// - Throws: 寫入序號檔失敗時丟出錯誤
    func launchAfterRepeatedTerminations(
        of device: MigrationTestDevice,
        buildPrimaryStore: MigrationPrimaryStore = .swiftData,
        database: (any BuyLedgerDatabaseProtocol)? = nil
    ) async throws -> MigrationTestLaunch {
        let stateStore = makeStateStore(of: device)
        for _ in 1...3 {
            try stateStore.recordUnfinishedLaunch()
        }
        return await device.launch(
            device.makeAssembly(buildPrimaryStore: buildPrimaryStore, database: database)
        )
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
