//
//  LandingProcedureTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/24.
//

import Foundation
import SwiftData
import Testing

@testable import BuyLedger

/// 啟動時把共用資料庫的資料寫回 SwiftData 的單元測試，使用真正的兩個資料庫與狀態檔
struct LandingProcedureTests {

    // MARK: - Properties

    /// 匯入時的照片
    private let importedPhoto = Data([1, 2, 3])

    /// 改用共用資料庫之後的照片
    private let newerPhoto = Data([4, 5, 6])

    // spectra-scenario: shadow-dual-write / Returning to 2.7.0 after writes in a newer build
    /// 驗證共用資料庫多一筆訂單、換過一張照片時，先顯示準備中並寫好冷備份，寫回後兩邊相同才顯示主內容
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test
    func perform_共用資料庫有較新的資料_寫回後才顯示主內容() async throws {
        // Given
        let device = try MigrationTestDevice(
            inserting: [MigrationTestDevice.makeOrderRecord(photos: [importedPhoto])]
        )
        try await device.switchToSharedStore { orders in
            try await orders.upsertOrderPersistingPhotos(
                .fixture(id: "A0001", photos: [newerPhoto])
            )
            try await orders.upsertOrderPersistingPhotos(
                .fixture(id: "A0002", photos: [importedPhoto])
            )
        }

        // When
        let launch = await device.launch(
            device.makeAssembly(at: MigrationTestDevice.landingTime)
        )

        // Then
        let landedAt = EpochMilliseconds(MigrationTestDevice.landingTime)
        let status = try await launch.sharedStatus()
        #expect(launch.gates == [.checking, .preparing, .ready])
        #expect(launch.preparedMode == .imported)
        #expect(try device.legacyPhotos() == ["A0001": [newerPhoto], "A0002": [importedPhoto]])
        #expect(try await device.legacyChecksum() == launch.sharedChecksum())
        #expect(try device.landingBackupNames() == ["landing-20261225T093015123Z"])
        #expect(device.state?.primaryStore == .swiftData)
        #expect(device.state?.hasUnlandedSharedData == false)
        #expect(device.state?.landedAt == landedAt)
        #expect(device.state?.writerBuild == "2.7.0 (1)")
        #expect(status.landedAt == landedAt)
        #expect(status.landing == SharedLedgerStatus.Landing())
        #expect(
            try device.sharedMeta("alignmentLastResult") == """
                {"inserted":1,"updated":1,"removed":0,"backupName":"landing-20261225T093015123Z"}
                """
        )
        #expect(launch.operations.coordinator.permission == .shadow)
        try await launch.terminate()
        try device.remove()
    }

    /// 驗證狀態檔不見時，由共用資料庫的紀錄認出它是主要來源，一樣先寫回
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test
    func perform_狀態檔不見而共用資料庫沒有寫回過_一樣先寫回() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        try await device.switchToSharedStore { orders in
            try await orders.upsertOrder(.fixture(id: "A0002"))
        }
        try FileManager.default.removeItem(
            at: MigrationStateStoreTestSupport.stateFileURL(in: device.locations.rootDirectory)
        )

        // When
        let launch = await device.launch(
            device.makeAssembly(at: MigrationTestDevice.landingTime)
        )

        // Then
        #expect(launch.gates == [.checking, .preparing, .ready])
        #expect(try device.legacyPhotos().keys.sorted() == ["A0001", "A0002"])
        #expect(device.state?.primaryStore == .swiftData)
        try await launch.terminate()
        try device.remove()
    }

    // spectra-scenario: shadow-dual-write / The device clock was set back before the landing
    /// 驗證裝置時間比切換的時間早時，落地的時間仍晚於切換，之後發現不符可以重建共用資料庫
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test
    func perform_裝置時間早於切換時間_落地時間較晚且之後可以重建() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        let switchTime = MigrationTestDevice.landingTime.addingTimeInterval(86_400)
        try await device.switchToSharedStore(at: switchTime)
        let launch = await device.launch(
            device.makeAssembly(at: MigrationTestDevice.landingTime)
        )
        let landedAt = try await launch.sharedStatus().landedAt
        try await AlignmentTestSupport.saveSharedOrders(
            [.fixture(id: "A0009")],
            in: launch.operations.ledger.environment
        )

        // When
        let mode = await launch.perform(.compareStores)

        // Then
        let status = try await launch.sharedStatus()
        #expect(landedAt == EpochMilliseconds(EpochMilliseconds(switchTime).value + 1))
        #expect(device.state?.landedAt == landedAt)
        #expect(mode == .imported)
        #expect(status.shadow.mismatchCount == 1)
        #expect(status.orderCount == 1)
        #expect(try await launch.sharedChecksum() == device.legacyChecksum())
        try await launch.terminate()
        try device.remove()
    }

    /// 驗證切換的時間只記在狀態檔或只記在共用資料庫時，落地的時間仍晚於它
    ///
    /// - Parameter isRecordedInState: 時間是否只記在狀態檔
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test(arguments: [true, false])
    func perform_只有一邊記下切換時間_落地時間仍較晚(isRecordedInState: Bool) async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        let switchTime = MigrationTestDevice.landingTime.addingTimeInterval(86_400)
        try await device.switchToSharedStore(at: switchTime)
        if isRecordedInState {
            try device.setSharedMeta("primarySwitchedAt", to: nil)
        } else {
            let json = #"{"schemaVersion": 1, "primaryStore": "shared", "everSharedPrimary": true}"#
            try Data(json.utf8).write(
                to: MigrationStateStoreTestSupport.stateFileURL(in: device.locations.rootDirectory)
            )
        }

        // When
        let launch = await device.launch(
            device.makeAssembly(at: MigrationTestDevice.landingTime)
        )

        // Then
        let status = try await launch.sharedStatus()
        let landedAt = EpochMilliseconds(EpochMilliseconds(switchTime).value + 1)
        #expect(status.landedAt == landedAt)
        #expect(status.switchedAt == EpochMilliseconds(switchTime))
        #expect(device.state?.landedAt == landedAt)
        try await launch.terminate()
        try device.remove()
    }

    /// 驗證之前留下還沒重做的寫入時，落地已經確認兩邊相同，不用再比對一次
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test
    func perform_之前留下寫入的疑點_落地後結清而不再比對() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        try await device.switchToSharedStore()
        try MigrationStateStore(
            directory: device.locations.rootDirectory,
            writerBuild: "2.7.0 (1)"
        )
            .recordWriteIntent(5)

        // When
        let launch = await device.launch(
            device.makeAssembly(at: MigrationTestDevice.landingTime)
        )

        // Then
        #expect(launch.preparedMode == .imported)
        #expect(!launch.modes.contains(.comparing))
        #expect(launch.operations.coordinator.suspicion == nil)
        #expect(try await launch.sharedStatus().shadow.checkCount == 0)
        try await launch.terminate()
        try device.remove()
    }

    // spectra-scenario: shadow-dual-write / A photo file is missing from the shared database
    /// 驗證共用資料庫的照片檔不見而 SwiftData 有相同內容時，補回檔案、留下紀錄並完成
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test
    func perform_共用資料庫的照片檔不見_由SwiftData補回後完成() async throws {
        // Given
        let device = try MigrationTestDevice(
            inserting: [MigrationTestDevice.makeOrderRecord(photos: [importedPhoto])]
        )
        try await device.switchToSharedStore()
        try device.removeSharedPhotoFile(of: importedPhoto)

        // When
        let launch = await device.launch(
            device.makeAssembly(at: MigrationTestDevice.landingTime)
        )

        // Then
        let issues = try await launch.sharedStatus().issues
        #expect(launch.status.gate == .ready)
        #expect(issues.map(\.code) == ["photoFileRestored"])
        #expect(issues.map(\.reference) == ["A0001"])
        #expect(try await launch.sharedChecksum() == device.legacyChecksum())
        try await launch.terminate()
        try device.remove()
    }

    // spectra-scenario: shadow-dual-write / A photo file is missing from both stores
    /// 驗證照片在兩邊都找不到時，其他差異仍寫回 SwiftData，阻擋畫面指出訂單並可以用現有的資料繼續
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test
    func perform_照片在兩邊都找不到_寫回其他差異並指出訂單() async throws {
        // Given
        let device = try MigrationTestDevice(
            inserting: [MigrationTestDevice.makeOrderRecord(id: "A0005", photos: [importedPhoto])]
        )
        try await device.switchToSharedStore { orders in
            try await orders.upsertOrderPersistingPhotos(
                .fixture(id: "A0005", photos: [newerPhoto])
            )
            try await orders.upsertOrder(.fixture(id: "A0006"))
        }
        try device.removeSharedPhotoFile(of: newerPhoto)
        let stateFileData = device.stateFileData

        // When
        let launch = await device.launch(
            device.makeAssembly(at: MigrationTestDevice.landingTime)
        )

        // Then
        let reason = LaunchBlockReason.landingFailed(
            .photosMissing(orderIDs: ["A0005"]),
            attemptCount: 1
        )
        #expect(launch.blockReason == reason)
        #expect(reason.resolutions == [.retry, .continueWithLegacyStore])
        #expect(try device.legacyPhotos() == ["A0005": [importedPhoto], "A0006": []])
        #expect(device.stateFileData == stateFileData)
        try await launch.terminate()
        try device.remove()
    }

    // spectra-scenario: shadow-dual-write / A record is removed by the landing
    /// 驗證共用資料庫沒有的訂單先留下紀錄再從 SwiftData 刪除，並記下筆數與冷備份的名稱
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test
    func perform_共用資料庫沒有的訂單_留下紀錄後刪除() async throws {
        // Given
        let device = try MigrationTestDevice(
            inserting: ["A0001", "A0007"].map { MigrationTestDevice.makeOrderRecord(id: $0) }
        )
        try await device.switchToSharedStore { orders in
            try await orders.removeOrder("A0007")
        }

        // When
        let launch = await device.launch(
            device.makeAssembly(at: MigrationTestDevice.landingTime)
        )

        // Then
        let issues = try await launch.sharedStatus().issues
        #expect(launch.status.gate == .ready)
        #expect(try device.legacyPhotos().keys.sorted() == ["A0001"])
        #expect(issues.map(\.code) == ["alignmentRemoved"])
        #expect(issues.map(\.reference) == ["A0007"])
        #expect(
            try device.sharedMeta("alignmentLastResult") == """
                {"inserted":0,"updated":0,"removed":1,"backupName":"landing-20261225T093015123Z"}
                """
        )
        try await launch.terminate()
        try device.remove()
    }

    /// 驗證落地之後不會再匯入一次，之後的比對兩邊相同
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test
    func perform_落地之後_不重新匯入且比對相同() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        try await device.switchToSharedStore { orders in
            try await orders.upsertOrder(.fixture(id: "A0002"))
        }
        let launch = await device.launch(
            device.makeAssembly(at: MigrationTestDevice.landingTime)
        )

        // When
        let importedMode = await launch.perform(.importLegacyStore)
        let comparedMode = await launch.perform(.compareStores)

        // Then
        let shadow = try await launch.sharedStatus().shadow
        #expect(importedMode == .imported)
        #expect(comparedMode == .imported)
        #expect(device.summaries.count == 1)
        #expect(shadow.checkCount == 1)
        #expect(shadow.mismatchCount == 0)
        try await launch.terminate()
        try device.remove()
    }
}
