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

/// SwiftData 沒有訂單而共用資料庫有時，由使用者決定還原，或不還原並繼續的單元測試
struct EmptyLegacyStoreTests {

    // MARK: - Properties

    /// 共用資料庫裡的訂單編號
    private let orderIDs = (1...12).map { String(format: "A%04d", $0) }

    /// 第一筆訂單的照片
    private let photo = Data([1, 2, 3])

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
                LaunchBlock(
                    reason: reason,
                    legacyStore: .pending(orderCount: 0),
                    sharedOrderCount: 12
                )
            )
        )
        #expect(launch.gates.count == 2)
        #expect(
            reason.resolutions == (
                hasCompletionMarker
                    ? [.restoreFromSharedLedger, .moveSharedLedgerAside]
                    : [.moveSharedLedgerAside]
            )
        )
        #expect(device.stateFileData == stateFileData)
        #expect(try device.filePaths() == filePaths)
        #expect(try device.legacyPhotos().isEmpty)
        #expect(try await launch.sharedStatus().orderCount == 12)
        #expect(device.allSummaries.count == 1)
        try await launch.terminate()
        try device.remove()
    }

    // spectra-scenario: primary-store-switch / An empty legacy store on a landed device
    /// 驗證選擇還原後直接改用共用資料庫，訂單、照片與幣別清單都在；SwiftData 不寫入，記下它的資料只到上次匯入
    ///
    /// - Parameter unfinishedImportCount: 還原之前沒有結束的匯入次數，5 次時不再自動匯入
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test(arguments: [0, 5])
    func perform_選擇還原_改用共用資料庫而不寫入SwiftData(unfinishedImportCount: Int) async throws {
        // Given
        let device = try await makeDeviceWithoutLegacyRecords()
        try device.insert(
            [CurrencyMetadataRecord(code: "TWD", lastUpdated: MigrationTestValues().launchTime)]
        )
        let stateStore = makeStateStore(of: device)
        for _ in 0..<unfinishedImportCount {
            try stateStore.recordImportStart()
        }
        let legacyChecksum = try await device.legacyChecksum()
        let launch = await device.launchNextDay()

        // When
        let mode = await launch.perform(makeRequest(.restoreFromSharedLedger))

        // Then
        let retirement = LegacyStoreRetirement(
            stoppedAt: EpochMilliseconds(MigrationTestValues().nextDayTime),
            dataThrough: EpochMilliseconds(MigrationTestValues().launchTime)
        )
        let status = try await launch.sharedStatus()
        #expect(launch.gates.suffix(2) == [.preparing, .ready])
        #expect(mode == .sharedPrimary)
        #expect(device.state?.primaryStore == .shared)
        #expect(device.state?.switchedAt == retirement.retiredAt)
        #expect(device.state?.retirement == retirement)
        #expect(status.retirement == retirement)
        #expect(status.orderCount == 12)
        #expect(
            status.issues == [
                MigrationIssue(.legacyStoreBehind, detail: LegacyStoreLag.notCompared.rawValue),
            ]
        )
        #expect(try await launch.orders.fetchOrders().map(\.id).sorted() == orderIDs)
        #expect(try await launch.orders.fetchOrderPhotos("A0001") == [photo])
        #expect(try device.sharedCurrencyCodes() == ["TWD"])
        #expect(try await device.legacyChecksum() == legacyChecksum)
        #expect(try device.legacyPhotos().isEmpty)
        #expect(try device.landingBackupNames() == [])
        #expect(try device.movedAsideDirectoryNames() == [])
        try await launch.terminate()
        try device.remove()
    }

    // spectra-scenario: primary-store-switch / An empty legacy store on a landed device
    /// 驗證選擇還原、狀態檔寫入之後就終止時，下次啟動直接使用共用資料庫並補寫退役，不開啟 SwiftData
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test
    func perform_還原的狀態檔寫入之後終止_下次啟動使用共用資料庫() async throws {
        // Given
        let device = try await makeDeviceWithoutLegacyRecords()
        let legacyChecksum = try await device.legacyChecksum()
        // 共用資料庫寫不進切換的時間，留下的檔案和狀態檔寫好就終止相同
        try device.rejectSharedMeta("primarySwitchedAt")
        let interrupted = await device.launchNextDay()
        _ = await interrupted.perform(makeRequest(.restoreFromSharedLedger))
        let interruptedState = device.state
        let interruptedStatus = try await interrupted.sharedStatus()
        try await interrupted.terminate()
        try device.acceptSharedMeta("primarySwitchedAt")

        // When
        let launch = await device.launch(
            at: MigrationTestValues().nextDayTime.addingTimeInterval(60)
        )

        // Then
        let retirement = LegacyStoreRetirement(
            stoppedAt: EpochMilliseconds(MigrationTestValues().nextDayTime),
            dataThrough: EpochMilliseconds(MigrationTestValues().launchTime)
        )
        let status = try await launch.sharedStatus()
        #expect(interruptedState?.primaryStore == .shared)
        #expect(interruptedState?.retirement == retirement)
        #expect(interruptedStatus.switchedAt == nil)
        #expect(interruptedStatus.retirement == nil)
        #expect(launch.gates == [.checking, .ready])
        #expect(launch.preparedMode == .sharedPrimary)
        #expect(device.state == interruptedState)
        #expect(status.switchedAt == retirement.retiredAt)
        #expect(status.retirement == retirement)
        #expect(
            status.issues == [
                MigrationIssue(.legacyStoreBehind, detail: LegacyStoreLag.notCompared.rawValue),
            ]
        )
        #expect(try await launch.orders.fetchOrders().map(\.id).sorted() == orderIDs)
        #expect(try await launch.orders.fetchOrderPhotos("A0001") == [photo])
        #expect(device.summaries.count == 1)
        #expect(device.legacyStoreOpenings.last == 0)
        #expect(try await device.legacyChecksum() == legacyChecksum)
        try await launch.terminate()
        try device.remove()
    }

    // spectra-scenario: primary-store-switch / No legacy store while the shared database has orders
    /// 驗證裝置上沒有 SwiftData 而共用資料庫有訂單時由使用者選擇；選擇還原就使用它，選擇移開就保留它並從空白開始
    ///
    /// - Parameter isRestoring: 是否選擇使用共用資料庫的資料
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test(arguments: [true, false])
    func perform_沒有SwiftData而共用資料庫有訂單_由使用者選擇(isRestoring: Bool) async throws {
        // Given
        let device = try await makeDeviceWithoutLegacyRecords()
        try device.removeLegacyStoreFiles()
        let launch = await device.launchNextDay()
        let gate = launch.status.gate

        // When
        _ = await launch.perform(
            makeRequest(isRestoring ? .restoreFromSharedLedger : .moveSharedLedgerAside)
        )

        // Then
        let block = LaunchBlock(
            reason: .legacyStoreEmpty(canRestore: true),
            legacyStore: .missing,
            sharedOrderCount: 12
        )
        #expect(gate == .blocked(block))
        #expect(block.resolutions == [.restoreFromSharedLedger, .moveSharedLedgerAside])
        #expect(launch.status.gate == .ready)
        #expect(device.state?.primaryStore == .shared)
        #expect(device.state != nil)
        #expect(device.state?.retirement == nil)
        #expect(try await launch.sharedStatus().retirement == nil)
        #expect(try await launch.sharedStatus().orderCount == (isRestoring ? 12 : 0))
        #expect(try device.movedAsideDirectoryNames().count == (isRestoring ? 0 : 1))
        #expect(device.summaries.count == 1)
        #expect(!device.hasLegacyStoreFile)
        #expect(device.legacyStoreOpenings.last == 0)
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
            [CurrencyMetadataRecord(code: "TWD", lastUpdated: MigrationTestValues().launchTime)]
        )
        try device.rejectSharedCurrencies()
        let launch = await device.launchNextDay()

        // When
        let mode = await launch.perform(makeRequest(.restoreFromSharedLedger))

        // Then
        #expect(launch.status.gate == .ready)
        #expect(mode == .sharedPrimary)
        #expect(try device.sharedCurrencyCodes() == [])
        #expect(try await launch.orders.fetchOrders().map(\.id).sorted() == orderIDs)
        try await launch.terminate()
        try device.remove()
    }

    /// 驗證還原之後不再需要保留共用資料庫，等待重建的標記也不會讓它重新匯入或移開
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
        let launch = await device.launchNextDay()

        // When
        let mode = await launch.perform(makeRequest(.restoreFromSharedLedger))

        // Then
        #expect(launch.status.gate == .ready)
        #expect(mode == .sharedPrimary)
        #expect(launch.operations.stateStore.sequences == nil)
        #expect(device.state?.pendingMoveAsideDirectoryName == nil)
        #expect(try await launch.sharedStatus().orderCount == 12)
        #expect(device.summaries.count == 1)
        #expect(try device.movedAsideDirectoryNames() == [])
        try await launch.terminate()
        try device.remove()
    }

    /// 驗證裝置時間早於上次改回以 SwiftData 為主的時間時，還原記下的時間仍然比較晚，退役的紀錄才有效
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test
    func perform_裝置時間早於上次改回的時間_還原記下的時間仍較晚() async throws {
        // Given
        let device = try await makeDeviceWithoutLegacyRecords()
        let landedAt = EpochMilliseconds(
            MigrationTestValues().nextDayTime.addingTimeInterval(86_400)
        )
        try device.setStateFields([.landedAt: landedAt.value])
        try device.setSharedMeta("landedAt", to: "\(landedAt.value)")

        // When
        let launch = await device.launchNextDay()
        _ = await launch.perform(makeRequest(.restoreFromSharedLedger))

        // Then
        #expect(launch.status.gate == .ready)
        #expect(device.state?.switchedAt == EpochMilliseconds(landedAt.value + 1))
        #expect(device.state?.landedAt == landedAt)
        #expect(device.state?.isLegacyStoreRetired == true)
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
        let item = TestFileItem(url: root)
        try item.setPermissions(0o555)

        // When
        _ = await launch.perform(makeRequest(.restoreFromSharedLedger))

        // Then
        try item.setPermissions(0o755)
        let failedBlock = LaunchBlock(
            reason: .legacyStoreEmpty(canRestore: true),
            legacyStore: .pending(orderCount: 0),
            sharedOrderCount: 12,
            hasFailedResolution: true
        )
        #expect(launch.status.gate == .blocked(failedBlock))
        #expect(device.state?.primaryStore == .swiftData)
        #expect(try device.legacyPhotos().isEmpty)
        #expect(try await launch.sharedStatus().orderCount == 12)
        try await launch.terminate()
        try device.remove()
    }

    // spectra-scenario: primary-store-switch / Continuing without restoring keeps the shared database
    /// 驗證選擇不還原並繼續後，共用資料庫的訂單與照片移到另一個目錄保留，帳本從空白開始，之後不再移開
    ///
    /// - Parameter hasCompletionMarker: 共用資料庫是否有匯入完成的標記
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test(arguments: [true, false])
    func perform_選擇不還原並繼續_移開保留後從空白開始(
        hasCompletionMarker: Bool
    ) async throws {
        // Given
        let device = try await makeDeviceWithoutLegacyRecords()
        if !hasCompletionMarker {
            try device.setSharedMeta("importCompletedAt", to: nil)
        }
        try makeStateStore(of: device).recordKeepsLedgerOnRebuild(true)
        let launch = await device.launch(device.makeAssembly())

        // When
        let mode = await launch.perform(
            makeRequest(.moveSharedLedgerAside, canRestore: hasCompletionMarker)
        )

        // Then
        let status = try await launch.sharedStatus()
        #expect(launch.gates.suffix(2) == [.preparing, .ready])
        #expect(mode == .sharedPrimary)
        #expect(device.state?.primaryStore == .shared)
        #expect(status.importCompletedAt != nil)
        #expect(status.orderCount == 0)
        #expect(try device.legacyPhotos().isEmpty)
        #expect(try await device.legacyChecksum() == launch.sharedChecksum())
        #expect(device.state?.unfinishedImportCount == 0)
        #expect(device.state?.pendingMoveAsideDirectoryName == nil)
        #expect(launch.operations.stateStore.sequences == nil)
        let movedNames = try device.movedAsideDirectoryNames()
        #expect(movedNames.count == 1)
        let movedDirectory = device.locations.rootDirectory
            .appending(path: try #require(movedNames.first))
        let movedOrderIDs = try SQLiteTestDatabase(
            url: movedDirectory.appending(path: device.sharedDatabaseURL.lastPathComponent)
        ).firstColumnValues(of: "SELECT id FROM LedgerOrder ORDER BY id")
        let movedPhotoURL = movedDirectory
            .appending(path: device.locations.photosDirectory.lastPathComponent)
            .appending(path: photo.sha256)
        #expect(movedOrderIDs == orderIDs)
        #expect(FileManager.default.fileExists(atPath: movedPhotoURL.path))
        try await launch.terminate()
        try device.remove()
    }

    /// 驗證空間不夠接著匯入時說明需要多少空間而不移開，共用資料庫的訂單都還在，重試回到原本的選擇
    ///
    /// - Parameter hasCompletionMarker: 共用資料庫是否有匯入完成的標記
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test(arguments: [true, false])
    func perform_不還原並繼續而空間不夠_說明需要的空間並保留訂單(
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
            makeRequest(.moveSharedLedgerAside, canRestore: hasCompletionMarker)
        )

        // Then
        guard case .blocked(let block) = launch.status.gate,
              case .insufficientSpace(let requiredByteCount) = block.reason else {
            Issue.record("阻擋原因不是空間不足：\(String(describing: launch.blockReason))")
            return
        }
        #expect(requiredByteCount > 1_000)
        #expect(block.legacyStore == .pending(orderCount: 0))
        #expect(block.sharedOrderCount == 12)
        #expect(!block.hasFailedResolution)
        #expect(device.state?.pendingMoveAsideDirectoryName == nil)
        #expect(try device.movedAsideDirectoryNames() == [])
        _ = await launch.perform(.resolveBlock(.retry, reason: block.reason))
        #expect(launch.blockReason == .legacyStoreEmpty(canRestore: hasCompletionMarker))
        #expect(try await launch.sharedStatus().orderCount == 12)
        try await launch.terminate()
        try device.remove()
    }

    // spectra-scenario: legacy-store-import / The only copy of the orders must be rebuilt
    /// 驗證開啟共用資料庫時連續終止，而 SwiftData 只有之後新增的訂單時，重試會移開保留而不清空
    ///
    /// - Parameter retiredCount: 之前已經移開保留的份數，到了上限時使用者重試仍然多保留一份
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test(arguments: [0, 3])
    func perform_連續終止後新增訂單再重試_原本的訂單留在移開的目錄(retiredCount: Int) async throws {
        // Given
        let device = try await makeDeviceWithoutLegacyRecords()
        if retiredCount > 0 {
            _ = try device.makeMovedAsideDirectories(count: retiredCount)
        }
        let launch = try await launchAfterRepeatedTerminations(of: device)
        let isKeptWhileBlocked = launch.operations.stateStore.sequences?.keepsLedgerOnRebuild
        try device.insert([OrderRecord.fixture(id: "B0001")])

        // When
        let mode = await launch.perform(
            .resolveBlock(.retry, reason: .openingInterrupted(canMoveAside: true))
        )

        // Then
        // 沒有開啟共用資料庫，所以沒有它的筆數
        let suspendedBlock = LaunchBlock(
            reason: .openingInterrupted(canMoveAside: true),
            legacyStore: .pending(orderCount: 0)
        )
        #expect(launch.gates.prefix(2) == [.checking, .blocked(suspendedBlock)])
        #expect(isKeptWhileBlocked == true)
        #expect(launch.status.gate == .ready)
        #expect(mode == .sharedPrimary)
        #expect(launch.operations.stateStore.sequences == nil)
        #expect(try await launch.sharedStatus().orderCount == 1)
        let retiredNames = try device.movedAsideDirectoryNames()
        #expect(retiredNames.count == retiredCount + 1)
        let retiredName = try #require(retiredNames.max())
        let retiredOrderIDs = try SQLiteTestDatabase(
            url: device.locations.rootDirectory
                .appending(path: "\(retiredName)/BuyLedger-shared.db")
        ).firstColumnValues(of: "SELECT id FROM LedgerOrder ORDER BY id")
        #expect(retiredOrderIDs == orderIDs)
        try await launch.terminate()
        try device.remove()
    }

    // spectra-scenario: primary-store-switch / Opening keeps terminating the app and SwiftData has no order
    /// 驗證連續終止後 SwiftData 仍沒有訂單時，重試只開啟一次共用資料庫，不移開它，由使用者選擇
    ///
    /// - Parameter hasCompletionMarker: 有標記時共用資料庫等待重建，沒有時等待第一次匯入
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test(arguments: [true, false])
    func perform_連續終止後仍沒有訂單而重試_由使用者選擇(hasCompletionMarker: Bool) async throws {
        // Given
        let device = try await makeDeviceWithoutLegacyRecords()
        if hasCompletionMarker {
            try markRebuildPending(on: device)
        } else {
            try device.setSharedMeta("importCompletedAt", to: nil)
        }
        let suspendedLaunch = try await launchAfterRepeatedTerminations(of: device)

        // When
        _ = await suspendedLaunch.perform(
            .resolveBlock(.retry, reason: .openingInterrupted(canMoveAside: true))
        )
        let reasonAfterRetry = suspendedLaunch.blockReason
        let pendingDirectoryName = device.state?.pendingMoveAsideDirectoryName
        try await suspendedLaunch.terminate()
        let launch = await device.launch(device.makeAssembly())

        // Then
        let reason = LaunchBlockReason.legacyStoreEmpty(canRestore: hasCompletionMarker)
        #expect(reasonAfterRetry == reason)
        #expect(pendingDirectoryName == nil)
        #expect(
            launch.status.gate == .blocked(
                LaunchBlock(
                    reason: reason,
                    legacyStore: .pending(orderCount: 0),
                    sharedOrderCount: 12
                )
            )
        )
        #expect(try device.movedAsideDirectoryNames() == [])
        try await launch.terminate()
        try device.remove()
    }

    // spectra-scenario: primary-store-switch / An empty legacy store and a damaged shared database
    /// 驗證共用資料庫讀得到但已經毀損，而 SwiftData 沒有訂單時，重試不移開也不提供還原，使用者確認之後才移開保留並切換
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test
    func perform_毀損而沒有訂單時重試_確認後才移開() async throws {
        // Given
        let device = try await makeDeviceWithoutLegacyRecords()
        try SharedLedgerDamage.freePageCountChanged.apply(to: device)
        let suspendedLaunch = try await launchAfterRepeatedTerminations(of: device)

        let reason = LaunchBlockReason.switchNotCompleted(.sharedLedgerUnreadable)

        // When
        let mode = await suspendedLaunch.perform(
            .resolveBlock(.retry, reason: .openingInterrupted(canMoveAside: true))
        )
        let reasonAfterRetry = suspendedLaunch.blockReason
        let pendingDirectoryName = device.state?.pendingMoveAsideDirectoryName
        try await suspendedLaunch.terminate()
        let launch = await device.launch(device.makeAssembly())
        let gate = launch.status.gate
        let namesWhileBlocked = try device.movedAsideDirectoryNames()
        _ = await launch.perform(.resolveBlock(.moveSharedLedgerAside, reason: reason))

        // Then
        let block = LaunchBlock(
            reason: reason,
            legacyStore: .pending(orderCount: 0),
            sharedOrderCount: 12
        )
        #expect(mode == .needsAttention(.sharedLedgerUnreadable))
        #expect(reasonAfterRetry == reason)
        #expect(pendingDirectoryName == nil)
        #expect(gate == .blocked(block))
        #expect(block.resolutions == [.retry, .moveSharedLedgerAside])
        #expect(namesWhileBlocked == [])
        #expect(launch.status.gate == .ready)
        #expect(try device.movedAsideDirectoryNames().count == 1)
        #expect(try await launch.sharedStatus().orderCount == 0)
        try await launch.terminate()
        try device.remove()
    }

    /// 驗證共用資料庫已經毀損而且兩邊都沒有訂單時，重試可以移開它，重新匯入並切換
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test
    func perform_毀損而兩邊都沒有訂單時重試_移開後切換() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [CategoryRecord(name: "Snacks")])
        try await device.importLegacyStore()
        try SharedLedgerDamage.freePageCountChanged.apply(to: device)
        let launch = try await launchAfterRepeatedTerminations(of: device)

        // When
        let mode = await launch.perform(
            .resolveBlock(.retry, reason: .openingInterrupted(canMoveAside: true))
        )

        // Then
        #expect(launch.status.gate == .ready)
        #expect(mode == .sharedPrimary)
        #expect(device.state?.pendingMoveAsideDirectoryName == nil)
        #expect(try device.movedAsideDirectoryNames().count == 1)
        try await launch.terminate()
        try device.remove()
    }

    /// 驗證共用資料庫已經毀損而讀不到 SwiftData 的筆數時，重試不移開它，仍然阻擋
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test
    func perform_毀損而讀不到SwiftData的筆數時重試_不移開() async throws {
        // Given
        let device = try await makeDeviceWithoutLegacyRecords()
        try device.insert([OrderRecord.fixture(id: "B0001")])
        try SharedLedgerDamage.freePageCountChanged.apply(to: device)
        let launch = try await launchAfterRepeatedTerminations(
            of: device,
            database: LegacyDatabaseSpy(device.makeDatabase(), failingFromRead: 1)
        )

        // When
        _ = await launch.perform(
            .resolveBlock(.retry, reason: .openingInterrupted(canMoveAside: true))
        )

        // Then
        #expect(launch.blockReason == .switchNotCompleted(.legacyStoreUnavailable))
        #expect(device.state?.pendingMoveAsideDirectoryName == nil)
        #expect(try await launch.sharedStatus().orderCount == 12)
        #expect(try device.movedAsideDirectoryNames() == [])
        try await launch.terminate()
        try device.remove()
    }

    /// 驗證共用資料庫打不開而 SwiftData 沒有訂單時不自動移開，它可能有唯一的訂單；使用者確認之後才移開保留並切換
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test
    func perform_共用資料庫打不開而SwiftData沒有訂單_確認後才移開() async throws {
        // Given
        let device = try await makeDeviceWithoutLegacyRecords()
        try SharedLedgerDamage.fileTruncated.apply(to: device)
        let databaseData = try Data(contentsOf: device.sharedDatabaseURL)
        let filePaths = try device.filePaths()
        let reason = LaunchBlockReason.switchNotCompleted(.sharedLedgerUnreadable)
        let launch = await device.launchNextDay()
        let gate = launch.status.gate
        _ = await launch.perform(.resolveBlock(.retry, reason: reason))
        let reasonAfterRetry = launch.blockReason
        let filePathsWhileBlocked = try device.filePaths()

        // When
        _ = await launch.perform(.resolveBlock(.moveSharedLedgerAside, reason: reason))

        // Then
        let block = LaunchBlock(reason: reason, legacyStore: .pending(orderCount: 0))
        #expect(gate == .blocked(block))
        #expect(block.resolutions == [.retry, .moveSharedLedgerAside])
        #expect(reasonAfterRetry == reason)
        #expect(filePathsWhileBlocked == filePaths)
        #expect(launch.status.gate == .ready)
        let movedName = try #require(try device.movedAsideDirectoryNames().first)
        let movedDatabaseURL = device.locations.rootDirectory
            .appending(path: movedName)
            .appending(path: device.sharedDatabaseURL.lastPathComponent)
        #expect(try Data(contentsOf: movedDatabaseURL) == databaseData)
        #expect(try await launch.sharedStatus().orderCount == 0)
        try await launch.terminate()
        try device.remove()
    }

    /// 驗證讀不到 SwiftData 的筆數時不當成沒有訂單，切換中止並阻擋，共用資料庫的訂單不變
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test
    func perform_讀不到SwiftData的筆數_阻擋且不改變共用資料庫() async throws {
        // Given
        let device = try await makeDeviceWithoutLegacyRecords()
        let database = LegacyDatabaseSpy(device.makeDatabase(), failingFromRead: 1)

        // When
        let launch = await device.launch(device.makeAssembly(database: database))

        // Then
        #expect(launch.blockReason == .switchNotCompleted(.legacyStoreUnavailable))
        #expect(device.state?.primaryStore == .swiftData)
        #expect(try await launch.sharedStatus().orderCount == 12)
        try await launch.terminate()
        try device.remove()
    }
}

// MARK: - Private Method

private extension EmptyLegacyStoreTests {

    /// 建立匯入過 12 筆訂單與一個類別，之後 SwiftData 換成空資料庫的裝置
    ///
    /// - Returns: 只有共用資料庫有資料的裝置
    /// - Throws: 建立裝置或讀寫任何一個資料庫失敗時丟出錯誤
    func makeDeviceWithoutLegacyRecords() async throws -> MigrationTestDevice {
        let device = try MigrationTestDevice(
            inserting: [CategoryRecord(name: "Snacks")] + orderIDs.map { id in
                OrderRecord.fixture(id: id, photos: id == "A0001" ? [photo] : [])
            }
        )
        try await device.importLegacyStore()
        try device.removeLegacyRecords(of: OrderRecord.self)
        try device.removeLegacyRecords(of: CategoryRecord.self)
        return device
    }

    /// 直接操作裝置上的狀態檔與序號檔
    ///
    /// - Parameter device: 檔案所在的裝置
    /// - Returns: 沒有使用中的啟動時才可以寫入的狀態檔
    func makeStateStore(of device: MigrationTestDevice) -> MigrationStateStore {
        MigrationStateStore(
            directory: device.locations.rootDirectory,
            writerBuild: MigrationTestValues().appVersion
        )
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
    ///   - database: 取代 SwiftData 資料庫的物件，`nil` 時使用裝置上的資料庫
    /// - Returns: 沒有開啟共用資料庫，停在阻擋畫面的啟動
    /// - Throws: 寫入序號檔失敗時丟出錯誤
    func launchAfterRepeatedTerminations(
        of device: MigrationTestDevice,
        database: (any BuyLedgerDatabaseProtocol)? = nil
    ) async throws -> MigrationTestLaunch {
        let stateStore = makeStateStore(of: device)
        for _ in 1...3 {
            try stateStore.recordUnfinishedLaunch()
        }
        return await device.launch(device.makeAssembly(database: database))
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
