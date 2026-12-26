//
//  MigrationLandingSummaryTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/24.
//

import Foundation
import Testing

@testable import BuyLedger

/// `MigrationLandingSummary` 的單元測試
struct MigrationLandingSummaryTests {

    // MARK: - Properties

    /// 落地的每一種結果與遙測的代碼
    private static let outcomes: [(LaunchBlockReason?, MigrationLandingSummary.Outcome)] = [
        (nil, .completed),
        (.sharedUnavailable(.importNotCompleted), .refused),
        (.sharedUnavailable(.ordersMissing), .refused),
        (.legacyStoreEmpty(canRestore: true), .refused),
        (.switchAborted(.insufficientSpace), .refused),
        (.landingFailed(.notEqual, attemptCount: 1), .notEqual),
        (.landingFailed(.photosMissing(orderIDs: ["A0005"]), attemptCount: 1), .photosMissing),
        (.landingFailed(.failed, attemptCount: nil), .failed),
    ]

    // spectra-scenario: telemetry-transparency / Reporting a landing
    /// 驗證新增兩筆訂單並刪除一個類別的落地只送出規定的欄位，沒有訂單編號與類別名稱
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test
    func telemetryValues_新增訂單並刪除類別_只有筆數與耗時() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        try await device.switchToSharedStore { orders in
            try await orders.upsertOrder(.fixture(id: "A0002"))
            try await orders.upsertOrder(.fixture(id: "A0003"))
        }
        try device.insert([CategoryRecord(name: "Snacks")])

        // When
        let launch = await device.launch(
            device.makeAssembly(at: MigrationTestDevice.landingTime)
        )

        // Then
        #expect(
            device.landingSummaries.map(\.telemetryValues) == [
                [
                    "outcome": "completed",
                    "inserted": "2",
                    "updated": "0",
                    "removed": "1",
                    "durationSeconds": "0",
                ],
            ]
        )
        try await launch.terminate()
        try device.remove()
    }

    /// 驗證有照片找不到時仍送出一次摘要，帶著已經寫回的筆數而沒有訂單編號
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test
    func telemetryValues_照片在兩邊都找不到_帶著已經寫回的筆數() async throws {
        // Given
        let missingPhoto = Data([4, 5, 6])
        let device = try MigrationTestDevice(
            inserting: [MigrationTestDevice.makeOrderRecord(id: "A0005", photos: [Data([1])])]
        )
        try await device.switchToSharedStore { orders in
            try await orders.upsertOrderPersistingPhotos(
                .fixture(id: "A0005", photos: [missingPhoto])
            )
            try await orders.upsertOrder(.fixture(id: "A0006"))
        }
        try device.removeSharedPhotoFile(of: missingPhoto)

        // When
        let launch = await device.launch(
            device.makeAssembly(at: MigrationTestDevice.landingTime)
        )

        // Then
        let values = try #require(device.landingSummaries.first?.telemetryValues)
        #expect(device.landingSummaries.count == 1)
        #expect(values["outcome"] == "photosMissing")
        #expect(values["inserted"] == "1")
        #expect(!values.values.contains { $0.contains("A000") })
        try await launch.terminate()
        try device.remove()
    }

    /// 驗證每一種沒有完成的原因都對應到自己的代碼
    ///
    /// - Parameters:
    ///   - reason: 沒有完成的原因，完成時為 `nil`
    ///   - outcome: 預期的結果
    @Test(arguments: MigrationLandingSummaryTests.outcomes)
    func init_各種沒有完成的原因_對應到自己的代碼(
        reason: LaunchBlockReason?,
        outcome: MigrationLandingSummary.Outcome
    ) {
        // Given
        let counts = ReverseAlignment.Counts(insertedCount: 1, updatedCount: 2, removedCount: 3)

        // When
        let summary = MigrationLandingSummary(reason: reason, counts: counts, duration: 4.5)

        // Then
        #expect(
            summary.telemetryValues == [
                "outcome": outcome.rawValue,
                "inserted": "1",
                "updated": "2",
                "removed": "3",
                "durationSeconds": "5",
            ]
        )
    }
}
