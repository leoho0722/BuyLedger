//
//  WriteBackStoppedTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import Foundation
import Testing

@testable import BuyLedger

/// SwiftData 退役之後的寫入只進共用資料庫的單元測試，使用真正的兩個資料庫
struct WriteBackStoppedTests {

    // spectra-scenario: primary-store-switch / Writing after the write-back stopped
    // spectra-scenario: primary-store-switch / Saving an order on iOS
    /// 驗證新增、修改與刪除訂單都不寫入 SwiftData，也不留下寫入的序號；結果都在共用資料庫，下次啟動也相同
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test("新增、修改與刪除訂單都不寫入 SwiftData")
    func perform_退役後新增修改與刪除訂單_不寫入SwiftData() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [
            MigrationTestDevice.makeOrderRecord(id: "A0001"),
            MigrationTestDevice.makeOrderRecord(id: "A0002"),
        ])
        try await device.switchToSharedLedger()
        let checksum = try await device.legacyChecksum()
        let database = LegacyDatabaseSpy(device.makeDatabase())
        let launch = await device.launchNextDay(database: database)

        // When
        try await launch.orders.putOrder(.fixture(id: "B0001", photos: [Data([1, 2, 3])]))
        try await launch.orders.updateStatus("A0001", to: .shipping)
        try await launch.orders.removeOrder("A0002")
        try await launch.terminate()
        let nextLaunch = await device.launch(
            at: MigrationTestDevice.nextDayTime.addingTimeInterval(60),
            database: database
        )

        // Then
        let orders = try await nextLaunch.orders.fetchOrders()
        let sequenceURL = MigrationStateStoreTestSupport.sequenceFileURL(
            in: device.locations.rootDirectory
        )
        #expect(device.state?.isLegacyStoreRetired == true)
        #expect(nextLaunch.gates == [.checking, .ready])
        #expect(Set(orders.map(\.id)) == ["A0001", "B0001"])
        #expect(orders.first { $0.id == "A0001" }?.status == .shipping)
        #expect(try await nextLaunch.orders.fetchOrderPhotos("B0001") == [Data([1, 2, 3])])
        #expect(database.writeCount == 0)
        #expect(!FileManager.default.fileExists(atPath: sequenceURL.path))
        #expect(try await device.legacyChecksum() == checksum)
        try await nextLaunch.terminate()
        try device.remove()
    }
}
