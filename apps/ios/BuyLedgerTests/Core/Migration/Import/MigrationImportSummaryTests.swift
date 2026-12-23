//
//  MigrationImportSummaryTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/24.
//

import Foundation
import Testing

@testable import BuyLedger

/// `MigrationImportSummary` 的單元測試，內容取自真正執行的匯入
struct MigrationImportSummaryTests {

    // MARK: - Tests

    // spectra-scenario: telemetry-transparency / Reporting a completed import
    /// 驗證匯入完成的摘要只有規定的欄位，而且沒有客戶姓名與訂單編號
    ///
    /// - Throws: 建立裝置或刪除目錄失敗時丟出錯誤
    @Test
    func telemetryValues_匯入完成_只有規定的欄位() async throws {
        // Given
        let device = try MigrationTestDevice(
            inserting: [
                CategoryRecord(name: "Snacks"),
                MigrationTestDevice.makeOrderRecord(
                    customerName: "Wang Xiaoming",
                    notes: "fragile"
                ),
            ]
        )
        let launch = await device.launch(device.makeAssembly())

        // When
        _ = await launch.operations.perform(.importLegacyStore)

        // Then
        #expect(
            device.summaries.map(\.telemetryValues) == [
                [
                    "outcome": "completed",
                    "durationSeconds": "0",
                    "appVersion": "2.7.0 (1)",
                    "records.category": "1",
                    "records.paymentMethod": "0",
                    "records.orderSource": "0",
                    "records.reconciliationStatus": "0",
                    "records.feeItem": "0",
                    "records.campaign": "0",
                    "records.campaignReminderLink": "0",
                    "records.order": "1",
                ],
            ]
        )
        try await launch.operations.terminate()
        try device.remove()
    }

    // spectra-scenario: telemetry-transparency / Reporting an aborted import
    /// 驗證訂單編號重複而中止時，摘要有結果代碼與數量，沒有訂單編號與客戶姓名
    ///
    /// - Throws: 建立裝置或刪除目錄失敗時丟出錯誤
    @Test
    func telemetryValues_訂單編號重複而中止_只有代碼與數量() async throws {
        // Given
        let device = try MigrationTestDevice(
            inserting: [
                MigrationTestDevice.makeOrderRecord(customerName: "Wang Xiaoming"),
                MigrationTestDevice.makeOrderRecord(customerName: "Wang Xiaoming"),
            ]
        )
        let launch = await device.launch(device.makeAssembly())

        // When
        _ = await launch.operations.perform(.importLegacyStore)

        // Then
        let values = try #require(device.summaries.first?.telemetryValues)
        #expect(device.summaries.count == 1)
        #expect(values["outcome"] == "anomaliesFound")
        #expect(values["issues.duplicateOrderID"] == "1")
        #expect(values.filter { $0.key.hasPrefix("issues.") }.count == 1)
        #expect(!values.values.contains { $0.contains("A0001") || $0.contains("Wang Xiaoming") })
        try await launch.operations.terminate()
        try device.remove()
    }

    /// 驗證耗時取整秒，匯入期間系統時間往回調時記為 0
    ///
    /// - Parameters:
    ///   - duration: 匯入花的秒數
    ///   - expected: 摘要的秒數
    @Test(arguments: [(2.4, 2), (2.5, 3), (-60, 0)])
    func init_各種耗時_取整秒且不小於零(duration: TimeInterval, expected: Int) {
        // Given
        let result = LegacyImportResult(outcome: .completed, recordCounts: [:], findings: [])

        // When
        let summary = MigrationImportSummary(
            result: result,
            duration: duration,
            appVersion: "2.7.0 (1)"
        )

        // Then
        #expect(summary.durationSeconds == expected)
    }
}
