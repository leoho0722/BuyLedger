//
//  SharedPrimaryRecoveryTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/24.
//

import Foundation
import Testing

@testable import BuyLedger

/// 切換之後共用資料庫不能使用、由使用者確認移開它的單元測試，使用真正的兩個資料庫與狀態檔
struct SharedPrimaryRecoveryTests {

    // MARK: - Properties

    /// 兩邊都有的訂單
    private let orderIDs = ["A0001", "A0002"]

    /// 第一筆訂單的照片
    private let photo = Data([1, 2, 3])

    /// 隔天移開之後的目錄名
    private let movedAsideName = "BuyLedger-shared-retired-20261225T093015123Z"

    // spectra-scenario: primary-store-switch / A truncated database file
    // spectra-scenario: primary-store-switch / The shared database file is missing
    // spectra-scenario: legacy-store-import / A missing completion marker after the switch
    /// 驗證每一種不能使用的情況都只顯示阻擋畫面：不匯入、不建立檔案，狀態檔不變，也不開啟 SwiftData
    ///
    /// - Parameter damage: 不能使用的原因
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test(arguments: SharedLedgerDamage.allCases)
    func perform_共用資料庫不能使用_只顯示阻擋畫面(damage: SharedLedgerDamage) async throws {
        // Given
        let device = try await makeSwitchedDevice()
        try damage.apply(to: device)
        let checksum = try await device.legacyChecksum()
        let stateFileData = device.stateFileData
        let filePaths = try device.filePaths()

        // When
        let launch = await device.launchNextDay()
        _ = await launch.perform(.cleanUpAfterLaunch)

        // Then
        let block = LaunchBlock(
            reason: .sharedUnavailable(damage.cause),
            legacyStore: .retired(
                dataThrough: EpochMilliseconds(MigrationTestValues().switchTime),
                isStored: true
            ),
            sharedOrderCount: damage.readableOrderCount(of: orderIDs.count)
        )
        #expect(launch.gates == [.checking, .blocked(block)])
        #expect(block.resolutions == [.retry, .moveSharedLedgerAside])
        #expect(device.summaries.count == 1)
        #expect(device.stateFileData == stateFileData)
        #expect(try device.filePaths() == filePaths)
        #expect(try await device.legacyChecksum() == checksum)
        #expect(device.legacyStoreOpenings.last == 0)
        try await launch.terminate()
        try device.remove()
    }

    // spectra-scenario: primary-store-switch / An empty database recorded as primary
    /// 驗證共用資料庫沒有匯入完成的標記時，不補寫切換的時間，SwiftData 也不變
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test
    func perform_沒有匯入完成的標記_不補寫切換的時間() async throws {
        // Given
        let device = try await makeSwitchedDevice()
        try SharedLedgerDamage.completionMarkerRemoved.apply(to: device)
        try device.setSharedMeta("primarySwitchedAt", to: nil)
        let checksum = try await device.legacyChecksum()

        // When
        let launch = await device.launchNextDay()

        // Then
        #expect(launch.blockReason == .sharedUnavailable(.importNotCompleted))
        #expect(try device.sharedMeta("primarySwitchedAt") == nil)
        #expect(try await device.legacyChecksum() == checksum)
        try await launch.terminate()
        try device.remove()
    }

    // spectra-scenario: primary-store-switch / Moving aside after confirmation
    /// 驗證確認移開之後，原本的目錄與照片改名保留，不匯入 SwiftData，由使用者決定怎麼開始
    ///
    /// - Parameter damage: 不能使用的原因
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test(arguments: SharedLedgerDamage.allCases)
    func perform_確認移開_保留原本的檔案並顯示復原畫面(damage: SharedLedgerDamage) async throws {
        // Given
        let device = try await makeSwitchedDevice()
        try damage.apply(to: device)
        let checksum = try await device.legacyChecksum()
        let retirement = try #require(device.state?.retirement)
        let launch = await device.launchNextDay()

        // When
        _ = await launch.perform(
            .resolveBlock(.moveSharedLedgerAside, reason: .sharedUnavailable(damage.cause))
        )

        // Then
        let isMoved = damage != .directoryRemoved
        let block = LaunchBlock(
            reason: .legacyStoreRetired,
            legacyStore: .retired(
                dataThrough: EpochMilliseconds(MigrationTestValues().switchTime),
                isStored: true
            ),
            sharedOrderCount: 0
        )
        #expect(launch.status.gate == .blocked(block))
        #expect(block.resolutions == [.startEmpty, .importRetiredStore])
        #expect(device.state?.primaryStore == .swiftData)
        #expect(device.state?.retirement == retirement)
        #expect(try await launch.sharedStatus().retirement == retirement)
        #expect(device.state?.pendingMoveAsideDirectoryName == nil)
        #expect(try device.movedAsideDirectoryNames() == (isMoved ? [movedAsideName] : []))
        #expect(
            FileManager.default.fileExists(atPath: movedPhotoURL(on: device).path) == isMoved
        )
        #expect(device.summaries.count == 1)
        #expect(try device.landingBackupNames() == [])
        #expect(try await device.legacyChecksum() == checksum)
        #expect(device.legacyStoreOpenings.last == 0)
        try await launch.terminate()
        try device.remove()
    }

    // spectra-scenario: primary-store-switch / Interrupted before the directory is moved
    // spectra-scenario: primary-store-switch / A retired device without a primary shared database
    /// 驗證確認移開之後不論在哪一步終止，下次啟動都先移開再顯示復原畫面，只留一份舊資料，也不開啟 SwiftData
    ///
    /// - Parameter stop: 在哪一步之後終止
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test(arguments: MoveAsideStop.allCases)
    func perform_移開途中終止_下次啟動移開後顯示復原畫面(stop: MoveAsideStop) async throws {
        // Given
        let device = try await makeSwitchedDevice()
        try SharedLedgerDamage.fileTruncated.apply(to: device)
        let databaseData = try Data(contentsOf: device.sharedDatabaseURL)
        let checksum = try await device.legacyChecksum()
        let retirement = try #require(device.state?.retirement)
        try await stop.interruptMove(on: device)
        let progress = try MoveAsideStop.Progress(device)

        // When
        let launch = await device.launch(
            at: MigrationTestValues().nextDayTime.addingTimeInterval(60)
        )

        // Then
        let movedDatabaseURL = device.locations.rootDirectory
            .appending(path: movedAsideName)
            .appending(path: device.sharedDatabaseURL.lastPathComponent)
        #expect(progress == stop.expectedProgress)
        #expect(launch.blockReason == .legacyStoreRetired)
        #expect(device.state?.primaryStore == .swiftData)
        #expect(device.state?.retirement == retirement)
        #expect(device.state?.pendingMoveAsideDirectoryName == nil)
        #expect(try device.movedAsideDirectoryNames() == [movedAsideName])
        #expect(try Data(contentsOf: movedDatabaseURL) == databaseData)
        #expect(try await launch.sharedStatus().orderCount == 0)
        #expect(device.summaries.count == 1)
        #expect(try await device.legacyChecksum() == checksum)
        #expect(device.legacyStoreOpenings.last == 0)
        try await launch.terminate()
        try device.remove()
    }

    /// 驗證記不下要移開時不改變任何檔案，維持同一個原因並說明沒有做成
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test
    func perform_狀態檔寫不進去_移開沒有開始() async throws {
        // Given
        let device = try await makeSwitchedDevice()
        try SharedLedgerDamage.fileTruncated.apply(to: device)
        let stateFileData = device.stateFileData
        let filePaths = try device.filePaths()
        let launch = await device.launchNextDay()
        let root = device.locations.rootDirectory
        let item = TestFileItem(url: root)
        try item.setPermissions(0o555)

        // When
        _ = await launch.perform(
            .resolveBlock(.moveSharedLedgerAside, reason: .sharedUnavailable(.unreadable))
        )

        // Then
        try item.setPermissions(0o755)
        #expect(
            launch.status.gate == .blocked(
                LaunchBlock(
                    reason: .sharedUnavailable(.unreadable),
                    legacyStore: .retired(
                        dataThrough: EpochMilliseconds(MigrationTestValues().switchTime),
                        isStored: true
                    ),
                    hasFailedResolution: true
                )
            )
        )
        #expect(device.stateFileData == stateFileData)
        #expect(try device.filePaths() == filePaths)
        try await launch.terminate()
        try device.remove()
    }
}

// MARK: - Private Method

private extension SharedPrimaryRecoveryTests {

    /// 移開之後照片檔的位置
    ///
    /// - Parameter device: 執行的裝置
    /// - Returns: 照片檔的位置，檔案不一定存在
    func movedPhotoURL(on device: MigrationTestDevice) -> URL {
        device.locations.rootDirectory
            .appending(path: movedAsideName)
            .appending(path: device.locations.photosDirectory.lastPathComponent)
            .appending(path: photo.sha256)
    }

    /// 建立已經以共用資料庫為主、兩邊各有兩筆訂單的裝置
    ///
    /// - Returns: 沒有啟動中的裝置
    /// - Throws: 建立裝置或關閉共用資料庫失敗時丟出錯誤
    func makeSwitchedDevice() async throws -> MigrationTestDevice {
        let device = try MigrationTestDevice(
            inserting: orderIDs.map { id in
                OrderRecord.fixture(id: id, photos: id == "A0001" ? [photo] : [])
            }
        )
        try await device.switchToSharedLedger()
        return device
    }
}
