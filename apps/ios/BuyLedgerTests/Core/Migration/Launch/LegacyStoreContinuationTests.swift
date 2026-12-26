//
//  LegacyStoreContinuationTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/24.
//

import Foundation
import Testing

@testable import BuyLedger

/// 使用者選擇以 SwiftData 現有的資料繼續的單元測試，使用真正的兩個資料庫與狀態檔
struct LegacyStoreContinuationTests {

    // spectra-scenario: shadow-dual-write / The user continues with the data on this device
    /// 驗證確認繼續之後寫好冷備份、改回以 SwiftData 為主、移開共用資料庫並重新匯入
    ///
    /// - Parameter damage: 共用資料庫不能使用的原因
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test(arguments: SharedStoreDamage.allCases)
    func perform_以現有的資料繼續_備份後移開並重新匯入(damage: SharedStoreDamage) async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        try await device.switchToSharedStore()
        try damage.apply(to: device)
        let checksum = try await device.legacyChecksum()
        let launch = await device.launch(
            device.makeAssembly(at: MigrationTestDevice.landingTime)
        )

        // When
        let continuedMode = await launch.perform(
            .resolveBlock(.continueWithLegacyStore, reason: .sharedUnavailable(damage.cause))
        )
        let gate = launch.status.gate
        let importedMode = await launch.perform(.importLegacyStore)

        // Then
        #expect(continuedMode == .notImported)
        #expect(gate == .ready)
        #expect(importedMode == .imported)
        #expect(try device.landingBackupNames() == ["landing-20261225T093015123Z"])
        #expect(
            try device.movedAsideDirectoryNames() == (
                damage == .directoryRemoved
                    ? []
                    : ["BuyLedger-shared-retired-20261225T093015123Z"]
            )
        )
        #expect(
            device.state == MigrationState(
                primaryStore: .swiftData,
                writerBuild: "2.7.0 (1)",
                hasUnlandedSharedData: false,
                switchedAt: EpochMilliseconds(
                    MigrationTestDevice.launchTime.addingTimeInterval(3_600)
                ),
                landedAt: EpochMilliseconds(MigrationTestDevice.landingTime)
            )
        )
        #expect(try await device.legacyChecksum() == checksum)
        #expect(try await launch.sharedChecksum() == checksum)
        #expect(launch.operations.coordinator.permission == .shadow)
        try await launch.terminate()
        try device.remove()
    }

    // spectra-scenario: shadow-dual-write / Statistics after moving the database aside
    /// 驗證共用資料庫還讀得到時，繼續並重新匯入之後，新的共用資料庫沿用影子期的統計
    ///
    /// - Parameter damage: 共用資料庫不能使用、但仍讀得到的原因
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test(arguments: [SharedStoreDamage.completionMarkerRemoved, .ordersRemoved])
    func perform_共用資料庫讀得到時繼續_沿用影子期統計(damage: SharedStoreDamage) async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        try await device.switchToSharedStore()
        try device.setSharedMeta("shadowCheckCount", to: "30")
        try device.setSharedMeta("shadowMismatchCount", to: "2")
        try damage.apply(to: device)
        let launch = await device.launch(
            device.makeAssembly(at: MigrationTestDevice.landingTime)
        )

        // When
        _ = await launch.perform(
            .resolveBlock(.continueWithLegacyStore, reason: .sharedUnavailable(damage.cause))
        )
        let mode = await launch.perform(.importLegacyStore)

        // Then
        let status = try await launch.sharedStatus()
        #expect(mode == .imported)
        #expect(
            try device.movedAsideDirectoryNames()
                == ["BuyLedger-shared-retired-20261225T093015123Z"]
        )
        #expect(status.shadow.checkCount == 30)
        #expect(status.shadow.mismatchCount == 2)
        try await launch.terminate()
        try device.remove()
    }

    // spectra-scenario: shadow-dual-write / A photo file is missing from both stores
    /// 驗證只有照片找不到時選擇繼續，沿用落地的冷備份，已經更新的資料都保留
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test
    func perform_照片找不到時繼續_沿用冷備份並保留更新的資料() async throws {
        // Given
        let missingPhoto = Data([4, 5, 6])
        let remainingPhotos = [Data([7, 8, 9]), Data([10, 11, 12])]
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        try await device.switchToSharedStore { orders in
            try await orders.upsertOrderPersistingPhotos(
                .fixture(id: "A0005", photos: [missingPhoto] + remainingPhotos)
            )
            try await orders.upsertOrder(.fixture(id: "A0006"))
        }
        try device.removeSharedPhotoFile(of: missingPhoto)
        let landingLaunch = await device.launch(
            device.makeAssembly(at: MigrationTestDevice.landingTime)
        )
        try await landingLaunch.terminate()
        let launch = await device.launch(
            device.makeAssembly(at: MigrationTestDevice.landingTime.addingTimeInterval(60))
        )
        let reason = try #require(launch.blockReason)

        // When
        _ = await launch.perform(.resolveBlock(.continueWithLegacyStore, reason: reason))
        let mode = await launch.perform(.importLegacyStore)

        // Then
        #expect(
            reason == .landingFailed(.photosMissing(orderIDs: ["A0005"]), attemptCount: 2)
        )
        #expect(launch.status.gate == .ready)
        #expect(mode == .imported)
        #expect(try device.landingBackupNames() == ["landing-20261225T093015123Z"])
        #expect(
            try device.legacyPhotos() == ["A0001": [], "A0005": remainingPhotos, "A0006": []]
        )
        #expect(remainingPhotos.allSatisfy { device.hasSharedPhotoFile(of: $0) })
        #expect(try await launch.sharedChecksum() == device.legacyChecksum())
        try await launch.terminate()
        try device.remove()
    }

    // spectra-scenario: shadow-dual-write / Continuing is interrupted
    /// 驗證寫好狀態檔、還沒移開就終止時，下次啟動先移開才顯示主內容，不落地，之後匯入
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test
    func perform_寫好狀態檔後終止_下次啟動移開而不落地() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        try await device.switchToSharedStore { orders in
            try await orders.upsertOrder(.fixture(id: "A0002"))
        }
        try device.setSharedMeta("landingAttemptCount", to: "2")
        let checksum = try await device.legacyChecksum()
        let interruptedLaunch = await device.launch(
            device.makeAssembly(at: MigrationTestDevice.landingTime)
        )
        let outcome = interruptedLaunch.operations.launch.continuation.record(
            status: try await interruptedLaunch.sharedStatus()
        )
        try await interruptedLaunch.terminate()

        // When
        let launch = await device.launch(
            device.makeAssembly(at: MigrationTestDevice.landingTime.addingTimeInterval(60))
        )
        let mode = await launch.perform(.importLegacyStore)

        // Then
        #expect(outcome == .recorded)
        #expect(launch.gates == [.checking, .ready])
        #expect(launch.preparedMode == .notImported)
        #expect(mode == .imported)
        #expect(
            try device.movedAsideDirectoryNames()
                == ["BuyLedger-shared-retired-20261225T093015123Z"]
        )
        #expect(device.state?.pendingMoveAsideDirectoryName == nil)
        #expect(try await device.legacyChecksum() == checksum)
        try await launch.terminate()
        try device.remove()
    }

    // spectra-scenario: shadow-dual-write / The migration state file cannot be read
    /// 驗證狀態檔讀不到時只顯示阻擋畫面而不寫檔，繼續之後把原本的檔案改名保留
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test
    func perform_狀態檔讀不到_繼續後保留原本的檔案() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        let root = device.locations.rootDirectory
        try MigrationStateStoreTestSupport.makeStateFileUnreadable(in: root)
        let filePaths = try device.filePaths()
        let launch = await device.launch(
            device.makeAssembly(at: MigrationTestDevice.landingTime)
        )
        let block = launch.status.gate
        let filePathsAfterLaunch = try device.filePaths()

        // When
        let mode = await launch.perform(
            .resolveBlock(.continueWithLegacyStore, reason: .stateFileUnavailable)
        )

        // Then
        #expect(
            block == .blocked(LaunchBlock(reason: .stateFileUnavailable, legacyOrderCount: 1))
        )
        #expect(filePathsAfterLaunch == filePaths)
        #expect(mode == .notImported)
        #expect(launch.status.gate == .ready)
        #expect(device.state?.primaryStore == .swiftData)
        #expect(
            try device.entryNames(in: root).contains(
                "BuyLedger-migration-state-unreadable-20261225T093015123Z.json"
            )
        )
        try await launch.terminate()
        try device.remove()
    }

    /// 驗證裝置時間早於切換的時間時，繼續之後記下的時間仍晚於切換，之後的比對可以重建
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test
    func perform_裝置時間早於切換時間_繼續後的時間仍較晚() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        let switchTime = MigrationTestDevice.landingTime.addingTimeInterval(86_400)
        try await device.switchToSharedStore(at: switchTime)
        try SharedStoreDamage.directoryRemoved.apply(to: device)
        let launch = await device.launch(
            device.makeAssembly(at: MigrationTestDevice.landingTime)
        )

        // When
        _ = await launch.perform(
            .resolveBlock(.continueWithLegacyStore, reason: .sharedUnavailable(.fileMissing))
        )

        // Then
        #expect(
            device.state?.landedAt == EpochMilliseconds(EpochMilliseconds(switchTime).value + 1)
        )
        try await launch.terminate()
        try device.remove()
    }

    /// 驗證空間不夠寫冷備份時不改變任何檔案，阻擋畫面改為說明需要的空間
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test
    func perform_空間不夠寫冷備份_不改變任何檔案() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        try await device.switchToSharedStore()
        try SharedStoreDamage.directoryRemoved.apply(to: device)
        let stateFileData = device.stateFileData
        let filePaths = try device.filePaths()
        let launch = await device.launch(
            device.makeAssembly(at: MigrationTestDevice.landingTime, availableCapacity: 1_000)
        )

        // When
        _ = await launch.perform(
            .resolveBlock(.continueWithLegacyStore, reason: .sharedUnavailable(.fileMissing))
        )

        // Then
        guard case .insufficientSpace(let requiredByteCount) = launch.blockReason else {
            Issue.record("阻擋原因不是空間不足：\(String(describing: launch.blockReason))")
            return
        }
        #expect(requiredByteCount > 1_000)
        #expect(device.stateFileData == stateFileData)
        #expect(try device.filePaths() == filePaths)
        try await launch.terminate()
        try device.remove()
    }

    /// 驗證冷備份寫不出來時維持同一個阻擋原因、說明沒有做成，狀態檔不變
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test
    func perform_冷備份寫不出來_維持阻擋並說明沒有做成() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        try await device.switchToSharedStore()
        try SharedStoreDamage.directoryRemoved.apply(to: device)
        let stateFileData = device.stateFileData
        try MigrationStateStoreTestSupport.setPermissions(
            0o555,
            at: device.locations.backupsDirectory
        )
        let launch = await device.launch(
            device.makeAssembly(at: MigrationTestDevice.landingTime)
        )

        // When
        _ = await launch.perform(
            .resolveBlock(.continueWithLegacyStore, reason: .sharedUnavailable(.fileMissing))
        )

        // Then
        #expect(
            launch.status.gate == .blocked(
                LaunchBlock(
                    reason: .sharedUnavailable(.fileMissing),
                    legacyOrderCount: 1,
                    hasFailedResolution: true
                )
            )
        )
        #expect(device.stateFileData == stateFileData)
        try await launch.terminate()
        try MigrationStateStoreTestSupport.setPermissions(
            0o755,
            at: device.locations.backupsDirectory
        )
        try device.remove()
    }
}
