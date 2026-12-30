//
//  NewInstallationTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerShared
import Foundation
import Testing

@testable import BuyLedger

/// 裝置上沒有 SwiftData 時直接以空的共用資料庫開始，以及從切換前的備份還原的單元測試，使用真正的檔案
struct NewInstallationTests {

    // spectra-scenario: primary-store-switch / A new installation
    /// 驗證第一次安裝直接以空的共用資料庫為主：不匯入，不建立 SwiftData 與冷備份；下次啟動也不顯示準備中
    ///
    /// - Throws: 建立裝置、讀寫共用資料庫或刪除目錄失敗時丟出錯誤
    @Test
    func perform_第一次安裝_以空的共用資料庫為主() async throws {
        // Given
        let device = try MigrationTestDevice()

        // When
        let launch = await device.launch()
        _ = await launch.perform(.cleanUpAfterLaunch)

        // Then
        let installedAt = EpochMilliseconds(MigrationTestDevice.switchTime)
        let status = try await launch.sharedStatus()
        #expect(launch.gates == [.checking, .ready])
        #expect(launch.preparedMode == .sharedPrimary)
        #expect(launch.status.legacyData == .absent)
        #expect(device.state?.primaryStore == .shared)
        #expect(device.state?.switchedAt == installedAt)
        #expect(device.state?.retirement == nil)
        #expect(status.legacyStoreAbsentAt == installedAt)
        #expect(status.importCompletedAt == nil)
        #expect(status.isEmpty)
        #expect(device.allSummaries.isEmpty)
        #expect(!device.hasLegacyStoreFile)
        #expect(
            !FileManager.default.fileExists(atPath: device.locations.backupsDirectory.path)
        )
        try await launch.orders.putOrder(.fixture(id: "B0001"))
        try await launch.terminate()

        let nextLaunch = await device.launchNextDay()
        #expect(nextLaunch.gates == [.checking, .ready])
        #expect(nextLaunch.status.legacyData == .absent)
        #expect(try await nextLaunch.orders.fetchOrders().map(\.id) == ["B0001"])
        #expect(!device.hasLegacyStoreFile)
        #expect(device.legacyStoreOpenings == [0, 0])
        try await nextLaunch.terminate()
        try device.remove()
    }

    /// 驗證共用資料庫已經記下沒有 SwiftData、狀態檔還沒改寫就終止時，下次啟動接著完成，保留第一次的時間
    ///
    /// - Throws: 建立裝置、讀寫共用資料庫或刪除目錄失敗時丟出錯誤
    @Test
    func perform_記下沒有SwiftData之後終止_下次啟動接著完成() async throws {
        // Given
        let device = try MigrationTestDevice()
        let operations = device.makeAssembly(at: MigrationTestDevice.launchTime).makeOperations()
        await operations.preparer.establishState(from: .missing)
        try #require(await operations.ledger.openOrCreate())
        try #require(await operations.ledger.markLegacyStoreAbsent())
        try await operations.ledger.environment.object.close()
        let interruptedStore = device.state?.primaryStore

        // When
        let launch = await device.launch()

        // Then
        #expect(interruptedStore == .swiftData)
        #expect(launch.gates == [.checking, .ready])
        #expect(launch.status.legacyData == .absent)
        #expect(device.state?.primaryStore == .shared)
        #expect(
            try await launch.sharedStatus().legacyStoreAbsentAt
                == EpochMilliseconds(MigrationTestDevice.launchTime)
        )
        #expect(!device.hasLegacyStoreFile)
        try await launch.terminate()
        try device.remove()
    }

    /// 驗證沒有 SwiftData 的裝置遺失狀態檔時，由共用資料庫的紀錄推斷，訂單都還在
    ///
    /// - Throws: 建立裝置、讀寫共用資料庫或刪除目錄失敗時丟出錯誤
    @Test
    func perform_沒有SwiftData而狀態檔遺失_由共用資料庫推斷() async throws {
        // Given
        let device = try MigrationTestDevice()
        let firstLaunch = await device.launch()
        try await firstLaunch.orders.putOrder(.fixture(id: "B0001"))
        try await firstLaunch.terminate()
        try FileManager.default.removeItem(
            at: MigrationStateStoreTestSupport.stateFileURL(in: device.locations.rootDirectory)
        )

        // When
        let launch = await device.launchNextDay()

        // Then
        #expect(launch.gates == [.checking, .ready])
        #expect(launch.status.legacyData == .absent)
        #expect(device.state?.primaryStore == .shared)
        #expect(try await launch.orders.fetchOrders().map(\.id) == ["B0001"])
        try await launch.terminate()
        try device.remove()
    }

    // spectra-scenario: primary-store-switch / Moving aside on an App Store installation
    /// 驗證沒有 SwiftData 的裝置確認移開打不開的共用資料庫之後，直接以空白帳本開始，不顯示復原畫面；移開的目錄與照片都保留
    ///
    /// - Throws: 建立裝置、讀寫共用資料庫或刪除目錄失敗時丟出錯誤
    @Test
    func perform_沒有SwiftData的裝置移開共用資料庫_直接從空白開始() async throws {
        // Given
        let photo = Data([1, 2, 3])
        let device = try MigrationTestDevice()
        let firstLaunch = await device.launch()
        try await firstLaunch.orders.putOrder(.fixture(id: "B0001", photos: [photo]))
        try await firstLaunch.terminate()
        try SharedLedgerDamage.fileTruncated.apply(to: device)
        let launch = await device.launchNextDay()
        let gate = launch.status.gate

        // When
        _ = await launch.perform(
            .resolveBlock(.moveSharedLedgerAside, reason: .sharedUnavailable(.unreadable))
        )

        // Then
        let movedName = "BuyLedger-shared-retired-20261225T093015123Z"
        let movedPhotoURL = device.locations.rootDirectory
            .appending(path: movedName)
            .appending(path: device.locations.photosDirectory.lastPathComponent)
            .appending(path: photo.sha256)
        #expect(gate == .blocked(LaunchBlock(reason: .sharedUnavailable(.unreadable))))
        #expect(launch.gates.suffix(2) == [.preparing, .ready])
        #expect(launch.status.legacyData == .absent)
        #expect(device.state?.primaryStore == .shared)
        #expect(try await launch.sharedStatus().isEmpty)
        #expect(try device.movedAsideDirectoryNames() == [movedName])
        #expect(FileManager.default.fileExists(atPath: movedPhotoURL.path))
        #expect(!device.hasLegacyStoreFile)
        try await launch.terminate()
        try device.remove()
    }

    /// 驗證共用資料庫建立不出來時阻擋而不顯示空的帳本，可以建立之後重試就開始使用
    ///
    /// - Throws: 建立裝置、讀寫共用資料庫、改變權限或刪除目錄失敗時丟出錯誤
    @Test
    func perform_共用資料庫建立不出來_阻擋且重試後開始使用() async throws {
        // Given
        let device = try MigrationTestDevice()
        let directory = device.locations.sharedDatabaseDirectory
        // 同名的檔案讓資料庫的目錄建立不出來，狀態檔仍寫得進去
        try Data().write(to: directory)
        let reason = LaunchBlockReason.sharedUnavailable(.notCreated)
        let launch = await device.launch()
        let blockReason = launch.blockReason
        try FileManager.default.removeItem(at: directory)

        // When
        _ = await launch.perform(.resolveBlock(.retry, reason: reason))

        // Then
        #expect(blockReason == reason)
        #expect(reason.resolutions == [.retry])
        #expect(launch.status.gate == .ready)
        #expect(launch.status.legacyData == .absent)
        try await launch.terminate()
        try device.remove()
    }

    // spectra-scenario: primary-store-switch / A device restored from a backup made before the switch
    /// 驗證還原切換之前的備份後只有 SwiftData 的檔案時，主內容出現之前匯入並切換，訂單與照片都相同並記下退役
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test
    func perform_還原切換前的備份_匯入訂單與照片後切換() async throws {
        // Given
        let photos = ["A0001": [Data([1, 2, 3]), Data([4, 5, 6])], "A0002": [Data([7, 8, 9])]]
        let device = try MigrationTestDevice(
            inserting: photos.map { id, photos in
                MigrationTestDevice.makeOrderRecord(id: id, photos: photos)
            }
        )

        // When
        let launch = await device.launch()

        // Then
        #expect(launch.gates == [.checking, .preparing, .ready])
        #expect(launch.status.legacyData == .imported)
        #expect(device.state?.primaryStore == .shared)
        #expect(device.state?.isLegacyStoreRetired == true)
        #expect(try await launch.sharedStatus().orderCount == photos.count)
        for (id, photos) in photos {
            #expect(try await launch.orders.fetchOrderPhotos(id) == photos)
        }
        #expect(device.legacyStoreOpenings == [1])
        try await launch.terminate()
        try device.remove()
    }
}
