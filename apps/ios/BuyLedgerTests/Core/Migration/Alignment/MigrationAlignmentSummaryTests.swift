//
//  MigrationAlignmentSummaryTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/24.
//

import Foundation
import Testing

@testable import BuyLedger

/// `MigrationAlignmentSummary` 的單元測試
struct MigrationAlignmentSummaryTests {

    // spectra-scenario: telemetry-transparency / Reporting an alignment
    /// 驗證對齊三筆訂單、其中一筆的照片在兩邊都找不到時，只送出一份摘要，內容只有代碼與筆數
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test
    func telemetryValues_對齊三筆且缺一張照片_只有代碼與筆數() async throws {
        // Given
        let photo = Data([1, 2, 3])
        let device = try MigrationTestDevice(
            inserting: [
                MigrationTestDevice.makeOrderRecord(id: "A0001", photos: [photo]),
                MigrationTestDevice.makeOrderRecord(id: "A0002"),
                MigrationTestDevice.makeOrderRecord(id: "A0003"),
            ]
        )
        try await device.launchSharedBuild().terminate()
        try device.changeSharedOrders()
        try device.removeSharedPhotoFile(of: photo)
        try device.replaceLegacyPhotos(ofOrder: "A0001", with: [])
        let launch = await device.launchSharedBuildNextDay()

        // When
        let mode = await launch.perform(.compareStoresDaily)

        // Then
        #expect(mode == .needsAttention(.photosMissing))
        #expect(device.alignmentSummaries.count == 1)
        let values = try #require(device.alignmentSummaries.first).telemetryValues
        #expect(values["alignment"] == "aligned")
        #expect(values["inserted"] == "0")
        #expect(values["updated"] == "3")
        #expect(values["removed"] == "0")
        #expect(values["ordersMissingPhotos"] == "1")
        for (key, value) in values {
            #expect(!"\(key)=\(value)".contains("A000"))
            #expect(!"\(key)=\(value)".contains("Amy"))
        }
        try await launch.terminate()
        try device.remove()
    }
}
