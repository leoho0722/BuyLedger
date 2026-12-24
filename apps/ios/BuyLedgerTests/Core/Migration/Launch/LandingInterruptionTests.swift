//
//  LandingInterruptionTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/24.
//

import Foundation
import SwiftData
import Testing

@testable import BuyLedger

/// 落地中斷、沒有做完與重做的單元測試，使用真正的兩個資料庫與狀態檔
struct LandingInterruptionTests {

    // MARK: - Properties

    /// 匯入時的照片
    private let importedPhoto = Data([1, 2, 3])

    /// 改用共用資料庫之後的照片
    private let newerPhoto = Data([4, 5, 6])

    // spectra-scenario: shadow-dual-write / The landing is interrupted
    /// 驗證照片寫到一半中斷時，下次啟動只寫剩下的訂單，並沿用第一次的冷備份
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test
    func perform_照片寫到一半中斷_下次啟動只寫剩下的並沿用備份() async throws {
        // Given
        let ids = (1...51).map { "A" + String($0 + 1_000) }
        let device = try MigrationTestDevice(
            inserting: ids.map {
                MigrationTestDevice.makeOrderRecord(id: $0, photos: [importedPhoto])
            }
        )
        try await device.switchToSharedStore { orders in
            for id in ids {
                try await orders.upsertOrderPersistingPhotos(.fixture(id: id, photos: [newerPhoto]))
            }
        }
        // 第一次寫入更新訂單的欄位，之後每次最多寫 50 筆訂單的照片
        let interruptedLaunch = await device.launch(
            device.makeAssembly(
                at: MigrationTestDevice.landingTime,
                database: OrderWriteRecordingDatabase(device.makeDatabase(), failingWrite: 3)
            )
        )
        let updatedCount = try device.legacyPhotos().values.count { $0 == [newerPhoto] }
        let primaryStore = device.state?.primaryStore
        try await interruptedLaunch.terminate()

        // When
        let recorder = OrderWriteRecordingDatabase(device.makeDatabase())
        let launch = await device.launch(
            device.makeAssembly(
                at: MigrationTestDevice.landingTime.addingTimeInterval(86_400),
                database: recorder
            )
        )

        // Then
        #expect(
            interruptedLaunch.blockReason == .landingFailed(.failed, attemptCount: 1)
        )
        #expect(updatedCount == 50)
        #expect(primaryStore == .shared)
        #expect(launch.gates == [.checking, .preparing, .ready])
        #expect(recorder.writes.flatMap(\.updatedOrderIDs) == ["A1051"])
        #expect(try device.landingBackupNames() == ["landing-20261225T093015123Z"])
        #expect(device.state?.primaryStore == .swiftData)
        #expect(try await device.legacyChecksum() == launch.sharedChecksum())
        try await launch.terminate()
        try device.remove()
    }

    /// 驗證中斷之前刪除的訂單，也算進完成時記下的筆數
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test
    func perform_刪除訂單之後中斷_完成時的筆數包含之前刪除的() async throws {
        // Given
        let device = try MigrationTestDevice(
            inserting: ["A0001", "A0007"].map {
                MigrationTestDevice.makeOrderRecord(id: $0, photos: [importedPhoto])
            }
        )
        try await device.switchToSharedStore { orders in
            try await orders.removeOrder("A0007")
            try await orders.upsertOrderPersistingPhotos(
                .fixture(id: "A0001", photos: [newerPhoto])
            )
        }
        let interruptedLaunch = await device.launch(
            device.makeAssembly(
                at: MigrationTestDevice.landingTime,
                database: OrderWriteRecordingDatabase(device.makeDatabase(), failingWrite: 2)
            )
        )
        let remainingIDs = try device.legacyPhotos().keys.sorted()
        try await interruptedLaunch.terminate()

        // When
        let launch = await device.launch(
            device.makeAssembly(at: MigrationTestDevice.landingTime.addingTimeInterval(60))
        )

        // Then
        #expect(remainingIDs == ["A0001"])
        #expect(launch.status.gate == .ready)
        #expect(
            try device.sharedMeta("alignmentLastResult") == """
                {"inserted":0,"updated":1,"removed":1,"backupName":"landing-20261225T093015123Z"}
                """
        )
        try await launch.terminate()
        try device.remove()
    }

    /// 驗證第二次寫回在刪除訂單之後中斷時，完成的筆數與備份名稱只算第二次的
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test
    func perform_第二次寫回刪除訂單之後中斷_筆數不含第一次的() async throws {
        // Given
        let device = try MigrationTestDevice(
            inserting: ["A0001", "A0007", "A0008"].map {
                MigrationTestDevice.makeOrderRecord(id: $0, photos: [importedPhoto])
            }
        )
        try await device.switchToSharedStore { orders in
            try await orders.removeOrder("A0007")
        }
        let firstLaunch = await device.launch(
            device.makeAssembly(at: MigrationTestDevice.landingTime)
        )
        #expect(firstLaunch.status.gate == .ready)
        try await firstLaunch.terminate()
        let secondLandingTime = MigrationTestDevice.landingTime.addingTimeInterval(2 * 86_400)
        try await device.switchToSharedStore(
            at: secondLandingTime.addingTimeInterval(-3_600)
        ) { orders in
            try await orders.removeOrder("A0008")
            try await orders.upsertOrderPersistingPhotos(
                .fixture(id: "A0001", photos: [newerPhoto])
            )
        }
        let interruptedLaunch = await device.launch(
            device.makeAssembly(
                at: secondLandingTime,
                database: OrderWriteRecordingDatabase(device.makeDatabase(), failingWrite: 2)
            )
        )
        try await interruptedLaunch.terminate()

        // When
        let launch = await device.launch(
            device.makeAssembly(at: secondLandingTime.addingTimeInterval(60))
        )

        // Then
        let removals = try await launch.sharedStatus().issues.filter {
            $0.code == "alignmentRemoved"
        }
        #expect(launch.status.gate == .ready)
        #expect(
            try device.sharedMeta("alignmentLastResult") == """
                {"inserted":0,"updated":1,"removed":1,"backupName":"landing-20261227T093015123Z"}
                """
        )
        #expect(
            removals.map { [$0.reference, $0.detail] } == [
                ["A0007", "landing-20261225T093015123Z"],
                ["A0008", "landing-20261227T093015123Z"],
            ]
        )
        try await launch.terminate()
        try device.remove()
    }

    // spectra-scenario: shadow-dual-write / A photo file is missing from both stores
    /// 驗證照片一直找不到時，第三次啟動不再自動寫回，仍然指出訂單並可以略過照片繼續
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test
    func perform_照片兩次都找不到_第三次啟動仍指出訂單() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        try await device.switchToSharedStore { orders in
            try await orders.upsertOrderPersistingPhotos(
                .fixture(id: "A0005", photos: [newerPhoto])
            )
        }
        try device.removeSharedPhotoFile(of: newerPhoto)
        for _ in 1...2 {
            let launch = await device.launch(
                device.makeAssembly(at: MigrationTestDevice.landingTime)
            )
            try await launch.terminate()
        }

        // When
        let launch = await device.launch(
            device.makeAssembly(at: MigrationTestDevice.landingTime.addingTimeInterval(60))
        )

        // Then
        let reason = LaunchBlockReason.landingFailed(
            .photosMissing(orderIDs: ["A0005"]),
            attemptCount: 2
        )
        #expect(!launch.gates.contains(.preparing))
        #expect(launch.blockReason == reason)
        #expect(reason.resolutions == [.retry, .continueWithLegacyStore])
        try await launch.terminate()
        try device.remove()
    }

    // spectra-scenario: shadow-dual-write / The landing is interrupted after the state was written
    /// 驗證狀態檔已經改回、共用資料庫還沒記下落地時間就中斷時，下次啟動只補寫時間
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test
    func perform_狀態檔改回之後中斷_下次啟動只補寫落地時間() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        try await landAndForgetTime(on: device)
        let checksum = try await device.legacyChecksum()

        // When
        let launch = await device.launch(
            device.makeAssembly(at: MigrationTestDevice.landingTime.addingTimeInterval(86_400))
        )

        // Then
        let status = try await launch.sharedStatus()
        #expect(launch.gates == [.checking, .ready])
        #expect(status.landedAt == EpochMilliseconds(MigrationTestDevice.landingTime))
        #expect(status.landing == SharedLedgerStatus.Landing())
        #expect(try device.landingBackupNames() == ["landing-20261225T093015123Z"])
        #expect(try await device.legacyChecksum() == checksum)
        try await launch.terminate()
        try device.remove()
    }

    // spectra-scenario: shadow-dual-write / A repair that keeps failing
    /// 驗證落地時間一直補寫不進去時，仍然顯示主內容，SwiftData 維持主要來源
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test(.timeLimit(.minutes(1)))
    func perform_落地時間補寫不進去_仍顯示主內容() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        try await landAndForgetTime(on: device)
        try device.rejectSharedMeta("landedAt")

        // When
        let launch = await device.launch(
            device.makeAssembly(at: MigrationTestDevice.landingTime.addingTimeInterval(86_400))
        )

        // Then
        #expect(launch.gates == [.checking, .ready])
        #expect(launch.preparedMode == .imported)
        #expect(try await launch.sharedStatus().landedAt == nil)
        #expect(device.state?.primaryStore == .swiftData)
        try await launch.terminate()
        try device.remove()
    }

    // spectra-scenario: shadow-dual-write / The landing cannot be verified
    /// 驗證更新兩次仍然不同時，不改狀態檔也不重建共用資料庫；第二次沒有完成後才可以用現有的資料繼續
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test
    func perform_更新兩次仍然不同_維持共用資料庫為主並阻擋() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        try await device.switchToSharedStore { orders in
            try await orders.upsertOrder(.fixture(id: "A0002"))
        }
        let stateFileData = device.stateFileData
        let spy = makeInterferingDatabase(on: device)

        // When
        let launch = await device.launch(
            device.makeAssembly(at: MigrationTestDevice.landingTime, database: spy)
        )
        let firstReason = launch.blockReason
        let alignmentCount = spy.writeCount
        _ = await launch.perform(
            .resolveBlock(.retry, reason: .landingFailed(.notEqual, attemptCount: 1))
        )

        // Then
        let status = try await launch.sharedStatus()
        #expect(firstReason == .landingFailed(.notEqual, attemptCount: 1))
        #expect(firstReason?.resolutions == [.retry])
        #expect(alignmentCount == 2)
        #expect(launch.blockReason == .landingFailed(.notEqual, attemptCount: 2))
        #expect(launch.blockReason?.resolutions == [.retry, .continueWithLegacyStore])
        #expect(device.stateFileData == stateFileData)
        #expect(status.importCompletedAt != nil)
        #expect(status.orderCount == 2)
        #expect(launch.operations.coordinator.permission != .shadow)
        try await launch.terminate()
        try device.remove()
    }

    // spectra-scenario: shadow-dual-write / Two landings were terminated
    /// 驗證兩次落地都中斷後不再自動執行，使用者重試才再做一次
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test
    func perform_兩次落地都中斷_使用者重試才再執行() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        try await device.switchToSharedStore { orders in
            try await orders.upsertOrder(.fixture(id: "A0002"))
        }
        try device.setSharedMeta("landingAttemptCount", to: "2")

        // When
        let launch = await device.launch(
            device.makeAssembly(at: MigrationTestDevice.landingTime)
        )
        let block = launch.status.gate
        let backupNames = try device.landingBackupNames()
        let orderIDs = try device.legacyPhotos().keys.sorted()
        let reason = LaunchBlockReason.landingFailed(.interrupted, attemptCount: 2)
        _ = await launch.perform(.resolveBlock(.retry, reason: reason))

        // Then
        #expect(
            block == .blocked(
                LaunchBlock(reason: reason, legacyOrderCount: 1, sharedOrderCount: 2)
            )
        )
        #expect(reason.resolutions == [.retry, .continueWithLegacyStore])
        #expect(backupNames == [])
        #expect(orderIDs == ["A0001"])
        #expect(launch.gates == [.checking, block, .preparing, .ready])
        #expect(try device.legacyPhotos().keys.sorted() == ["A0001", "A0002"])
        try await launch.terminate()
        try device.remove()
    }

    /// 驗證記不下落地的次數時，不備份也不改動 SwiftData，而且可以用現有的資料繼續
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test
    func perform_記不下次數_不改動資料並保留出口() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        try await device.switchToSharedStore { orders in
            try await orders.upsertOrder(.fixture(id: "A0002"))
        }
        try device.rejectSharedMeta("landingAttemptCount")
        let checksum = try await device.legacyChecksum()

        // When
        let launch = await device.launch(
            device.makeAssembly(at: MigrationTestDevice.landingTime)
        )

        // Then
        #expect(launch.blockReason == .landingFailed(.failed, attemptCount: nil))
        #expect(launch.blockReason?.resolutions == [.retry, .continueWithLegacyStore])
        #expect(try device.landingBackupNames() == [])
        #expect(try await device.legacyChecksum() == checksum)
        try await launch.terminate()
        try device.remove()
    }

    /// 驗證兩邊已經相同、狀態檔卻寫不進去時仍然阻擋，可以寫入之後重試就完成
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test
    func perform_狀態檔寫不進去_維持阻擋且重試後完成() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        try await device.switchToSharedStore()
        let root = device.locations.rootDirectory
        try MigrationStateStoreTestSupport.setPermissions(0o555, at: root)

        // When
        let launch = await device.launch(
            device.makeAssembly(at: MigrationTestDevice.landingTime)
        )
        let reason = try #require(launch.blockReason)
        let primaryStore = device.state?.primaryStore
        try MigrationStateStoreTestSupport.setPermissions(0o755, at: root)
        _ = await launch.perform(.resolveBlock(.retry, reason: reason))

        // Then
        #expect(reason == .landingFailed(.failed, attemptCount: 1))
        #expect(primaryStore == .shared)
        #expect(launch.status.gate == .ready)
        #expect(device.state?.primaryStore == .swiftData)
        try await launch.terminate()
        try device.remove()
    }

    /// 驗證空間不夠寫冷備份時不開始落地，也不計次
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test
    func perform_空間不夠寫冷備份_不開始落地也不計次() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        try await device.switchToSharedStore()
        let checksum = try await device.legacyChecksum()

        // When
        let launch = await device.launch(
            device.makeAssembly(at: MigrationTestDevice.landingTime, availableCapacity: 1_000)
        )

        // Then
        #expect(device.landingSummaries.isEmpty)
        guard case .insufficientSpace(let requiredByteCount) = launch.blockReason else {
            Issue.record("阻擋原因不是空間不足：\(String(describing: launch.blockReason))")
            return
        }
        #expect(requiredByteCount > 1_000)
        #expect(try await launch.sharedStatus().landing == SharedLedgerStatus.Landing())
        #expect(try device.landingBackupNames() == [])
        #expect(try await device.legacyChecksum() == checksum)
        #expect(device.state?.primaryStore == .shared)
        try await launch.terminate()
        try device.remove()
    }

    /// 驗證上一次的冷備份已經寫好時，空間不夠再寫一份也可以接著做完
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test
    func perform_冷備份已經寫好而空間不夠_沿用後完成() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        try await device.switchToSharedStore { orders in
            try await orders.upsertOrder(.fixture(id: "A0002"))
        }
        let interruptedLaunch = await device.launch(
            device.makeAssembly(
                at: MigrationTestDevice.landingTime,
                database: OrderWriteRecordingDatabase(device.makeDatabase(), failingWrite: 1)
            )
        )
        try await interruptedLaunch.terminate()

        // When
        let launch = await device.launch(
            device.makeAssembly(
                at: MigrationTestDevice.landingTime.addingTimeInterval(60),
                availableCapacity: 1_000
            )
        )

        // Then
        #expect(launch.status.gate == .ready)
        #expect(try device.landingBackupNames() == ["landing-20261225T093015123Z"])
        try await launch.terminate()
        try device.remove()
    }
}

// MARK: - Private Method

private extension LandingInterruptionTests {

    /// 完成一次落地，再清掉共用資料庫的落地時間，模擬寫完狀態檔就終止
    ///
    /// - Parameter device: 執行的裝置
    /// - Throws: 讀寫任何一個資料庫失敗時丟出錯誤
    func landAndForgetTime(on device: MigrationTestDevice) async throws {
        try await device.switchToSharedStore { orders in
            try await orders.upsertOrder(.fixture(id: "A0002"))
        }
        let launch = await device.launch(
            device.makeAssembly(at: MigrationTestDevice.landingTime)
        )
        #expect(launch.status.gate == .ready)
        try await launch.terminate()
        try device.setSharedMeta("landedAt", to: nil)
        try device.setSharedMeta("landingAttemptCount", to: "1")
        try device.setSharedMeta("landingBackupName", to: "landing-20261225T093015123Z")
    }

    /// 建立每次寫入之後都再多一筆訂單的資料庫，兩邊永遠不會相同
    ///
    /// - Parameter device: 執行的裝置
    /// - Returns: 計算寫入次數的資料庫
    func makeInterferingDatabase(on device: MigrationTestDevice) -> LegacyDatabaseSpy {
        let database = device.makeDatabase()
        return LegacyDatabaseSpy(
            database,
            afterWrite: {
                do throws(PersistenceError) {
                    try await database.write { context throws(PersistenceError) in
                        context.insert(OrderRecord(order: .fixture(id: UUID().uuidString)))
                    }
                } catch {
                    Issue.record("寫不進干擾用的訂單：\(String(describing: error))")
                }
            }
        )
    }
}
