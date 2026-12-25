//
//  SharedPrimaryWriteBackTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/24.
//

import BuyLedgerShared
import BuyLedgerSharedMigration
import Foundation
import Testing

@testable import BuyLedger

/// 以共用資料庫為主時，正式組裝的 Service 把寫入寫回 SwiftData 的單元測試，使用真正的兩個資料庫與狀態檔
struct SharedPrimaryWriteBackTests {

    // MARK: - Properties

    /// 新訂單的兩張照片
    private let photos = [Data([1, 2, 3]), Data([4, 5, 6])]

    // spectra-scenario: primary-store-switch / Creating an order with photos after the switch
    // spectra-scenario: primary-store-switch / Changing the status of an order with photos
    // spectra-scenario: primary-store-switch / Replacing the photo of an order
    /// 驗證新增、換照片與改狀態都寫回 SwiftData，照片相同而且改狀態不影響照片
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test(.timeLimit(.minutes(1)))
    func makeRuntime_切換後寫入訂單_照片與內容都寫回() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [])
        let assembly = device.makeAssembly(
            at: MigrationTestDevice.switchTime,
            buildPrimaryStore: .shared
        )
        let runtime = assembly.makeRuntime()
        await runtime.service.finishPreparing()
        let orders = makeOrderService(for: runtime, of: assembly)

        // When
        try await orders.createOrder(.fixture(id: "A0001", photos: photos))
        try await orders.createOrder(.fixture(id: "A0002", photos: [photos[0]]))
        let storedOrders = try await orders.fetchOrders()
        let first = try #require(storedOrders.first { $0.id == "A0001" })
        let second = try #require(storedOrders.first { $0.id == "A0002" })
        try await orders.saveOrderPersistingPhotos(
            .fixture(id: "A0002", photos: [photos[1]]),
            second
        )
        _ = try await orders.updateStatus([SeenOrder(first)], .delivered)
        await runtime.service.waitUntilIdle()

        // Then
        let report = try #require(await runtime.service.refreshedStatus().report)
        let legacyOrders = try await OrderService.swiftData(database: device.makeDatabase())
            .fetchOrders()
        #expect(try device.legacyPhotos() == ["A0001": photos, "A0002": [photos[1]]])
        #expect(legacyOrders.first { $0.id == "A0001" }?.status == .delivered)
        #expect(report.ledger.status?.recordCounts == report.legacyRecordCounts)
        #expect(report.ledger.status?.shadow.mismatchCount == 0)
        #expect(runtime.mirroring.coordinator.permission == .shadow)
        #expect(device.alignmentSummaries == [])
        try await assembly.environment.close()
        try device.remove()
    }

    // spectra-scenario: campaign-calendar-reminder / Link and timestamp persist across launches
    // spectra-scenario: campaign-calendar-reminder / Deleting the campaign removes its link
    /// 驗證切換後儲存的開團提醒在重新啟動之後，兩個資料庫都讀得到；刪除開團後兩邊都不留下提醒
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test
    func saveReminderLink_切換後重新啟動_兩邊都保留到開團刪除() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [])
        let link = CampaignReminderLink(
            eventIdentifier: "E1",
            reminderTimestamp: Date(timeIntervalSince1970: 1_775_001_600)
        )
        let database = device.makeDatabase()
        let firstLaunch = await device.launchSharedBuild()
        let firstService = firstLaunch.makeCampaignService(for: database)
        try await firstService.saveCampaign(.fixture(id: "C1", name: "四月團"))
        try await firstService.saveReminderLink("C1", link)
        await firstLaunch.operations.coordinator.waitUntilIdle()
        try await firstLaunch.terminate()

        // When
        let launch = await device.launchSharedBuild(
            at: MigrationTestDevice.landingTime.addingTimeInterval(60)
        )
        let service = launch.makeCampaignService(for: database)
        let legacyService = CampaignService.swiftData(database: database)
        let linksAfterRelaunch = [
            try await service.fetchReminderLinks(),
            try await legacyService.fetchReminderLinks()
        ]
        let eventIdentifier = try await service.removeCampaign("C1", "四月團")
        await launch.operations.coordinator.waitUntilIdle()
        let linksAfterRemoval = [
            try await service.fetchReminderLinks(),
            try await legacyService.fetchReminderLinks()
        ]

        // Then
        #expect(launch.preparedMode == .sharedPrimary)
        #expect(linksAfterRelaunch == [["C1": link], ["C1": link]])
        #expect(eventIdentifier == "E1")
        #expect(linksAfterRemoval == [[:], [:]])
        try await launch.terminate()
        try device.remove()
    }

    // spectra-scenario: shadow-dual-write / A write-back fails
    // spectra-scenario: shadow-dual-write / A mismatch after the switch
    /// 驗證寫回失敗時記下寫入的名稱，不用另外要求就比對並對齊，之後兩邊相同而且共用資料庫不變
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test(.timeLimit(.minutes(1)))
    func makeRuntime_寫回失敗_自動對齊() async throws {
        // Given
        let device = try MigrationTestDevice(
            inserting: [MigrationTestDevice.makeOrderRecord(id: "A0001")]
        )
        let assembly = device.makeAssembly(
            at: MigrationTestDevice.switchTime,
            buildPrimaryStore: .shared,
            database: OrderWriteRecordingDatabase(device.makeDatabase(), failingWrite: 1)
        )
        let runtime = assembly.makeRuntime()
        await runtime.service.finishPreparing()
        let orders = makeOrderService(for: runtime, of: assembly)

        // When
        try await orders.createOrder(.fixture(id: "B0001", photos: photos))
        await runtime.service.waitUntilIdle()

        // Then
        let status = try #require(await runtime.service.refreshedStatus().report?.ledger.status)
        let writeIssues = status.issues.filter { $0.code == "shadowResultMismatch" }
        #expect(writeIssues.count == 1)
        #expect(writeIssues.first?.detail.hasPrefix("createOrder ") == true)
        #expect(try device.legacyPhotos() == ["A0001": [], "B0001": photos])
        #expect(device.alignmentSummaries.map(\.outcomeCode) == ["aligned"])
        #expect(try device.movedAsideDirectoryNames() == [])
        #expect(runtime.mirroring.coordinator.permission == .shadow)
        #expect(runtime.mirroring.coordinator.suspicion == nil)
        try await assembly.environment.close()
        try device.remove()
    }

    // spectra-scenario: primary-store-switch / Opening an order whose photo file is damaged
    /// 驗證讀取時發現照片檔毀損會要求比對，由 SwiftData 補回，再讀一次就得到原本的照片
    ///
    /// - Parameter damage: 照片檔毀損的方式
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test(.timeLimit(.minutes(1)), arguments: PhotoDamage.allCases)
    func makeRuntime_讀到毀損的照片_補回之後讀得到(damage: PhotoDamage) async throws {
        // Given
        let device = try MigrationTestDevice(
            inserting: [MigrationTestDevice.makeOrderRecord(id: "A0001", photos: photos)]
        )
        let assembly = device.makeAssembly(
            at: MigrationTestDevice.switchTime,
            buildPrimaryStore: .shared
        )
        let runtime = assembly.makeRuntime()
        await runtime.service.finishPreparing()
        try damage.apply(to: photos[0], on: device)
        let orders = makeOrderService(for: runtime, of: assembly)

        // When
        await #expect(throws: PersistenceError.self) {
            try await orders.fetchOrderPhotos("A0001")
        }
        await runtime.service.waitUntilIdle()

        // Then
        #expect(try await orders.fetchOrderPhotos("A0001") == photos)
        #expect(try device.legacyPhotos() == ["A0001": photos])
        #expect(try device.alignmentBackupNames() == [])
        try await assembly.environment.close()
        try device.remove()
    }

    /// 驗證兩邊都沒有的照片只要求比對一次，之後再讀同一筆訂單不會重讀全部照片
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test(.timeLimit(.minutes(1)))
    func makeRuntime_讀到兩邊都沒有的照片_只比對一次() async throws {
        // Given
        let device = try MigrationTestDevice(
            inserting: [MigrationTestDevice.makeOrderRecord(id: "A0001", photos: [photos[0]])]
        )
        let assembly = device.makeAssembly(
            at: MigrationTestDevice.switchTime,
            buildPrimaryStore: .shared
        )
        let runtime = assembly.makeRuntime()
        await runtime.service.finishPreparing()
        try device.damageSharedPhotoFile(of: photos[0])
        try device.replaceLegacyPhotos(ofOrder: "A0001", with: [])
        let orders = makeOrderService(for: runtime, of: assembly)
        await #expect(throws: PersistenceError.self) {
            try await orders.fetchOrderPhotos("A0001")
        }
        await runtime.service.waitUntilIdle()
        let report = try #require(await runtime.service.refreshedStatus().report)
        let summaryCount = device.alignmentSummaries.count

        // When
        await #expect(throws: PersistenceError.self) {
            try await orders.fetchOrderPhotos("A0001")
        }
        await runtime.service.waitUntilIdle()

        // Then
        #expect(report.ledger.status?.orderIDsMissingPhotos == ["A0001"])
        #expect(summaryCount == 1)
        #expect(device.alignmentSummaries.count == 1)
        #expect(try device.alignmentBackupNames() == [])
        try await assembly.environment.close()
        try device.remove()
    }
}

// MARK: - Private Method

private extension SharedPrimaryWriteBackTests {

    /// 建立和正式程式相同的訂單 Service
    ///
    /// - Parameters:
    ///   - runtime: 一次啟動使用的遷移物件
    ///   - assembly: 建立 `runtime` 的組裝
    /// - Returns: 訂單 Service
    func makeOrderService(
        for runtime: MigrationRuntime,
        of assembly: MigrationAssembly
    ) -> OrderService {
        SharedOrderTestAccess(
            environment: KotlinReference(assembly.environment),
            makeUUID: { UUID() },
            writeRunner: runtime.mirroring.writeRunner,
            requestPhotoRepair: runtime.mirroring.requestPhotoRepair
        )
        .service
    }
}

// MARK: - Nested Types

extension SharedPrimaryWriteBackTests {

    /// 共用資料庫的照片檔毀損的方式
    enum PhotoDamage: CaseIterable, Sendable {

        /// 大小不變，內容不同
        case contentChanged

        /// 檔案被截短
        case truncated

        /// 檔案不見
        case missing

        /// 毀損一張照片的檔案，不改變紀錄
        ///
        /// - Parameters:
        ///   - photo: 照片原本的內容
        ///   - device: 照片所在的裝置
        /// - Throws: 寫入或刪除檔案失敗時丟出錯誤
        func apply(to photo: Data, on device: MigrationTestDevice) throws {
            switch self {
            case .contentChanged:
                try device.damageSharedPhotoFile(of: photo)

            case .truncated:
                try photo.dropLast().write(
                    to: device.locations.photosDirectory.appending(path: photo.sha256)
                )

            case .missing:
                try device.removeSharedPhotoFile(of: photo)
            }
        }
    }
}
