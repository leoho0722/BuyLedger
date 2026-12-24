//
//  MigrationSwitchSummaryTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/24.
//

import Foundation
import Testing

@testable import BuyLedger

/// `MigrationSwitchSummary` 的單元測試
struct MigrationSwitchSummaryTests {

    // MARK: - Properties

    /// 沒有切換的每一種原因與遙測的代碼
    private static let failures: [(SwitchFailure?, String)] = [
        (nil, "switched"),
        (.importNotCompleted(.insufficientSpace), "importNotCompleted"),
        (.legacyStoreUnreadable, "legacyStoreUnreadable"),
        (.legacyStoreEmpty, "legacyStoreEmpty"),
        (.notEqual, "notEqual"),
        (.resultsNotEqual, "resultsNotEqual"),
        (.comparisonNotRecorded, "comparisonNotRecorded"),
        (.currencyCacheNotCopied, "currencyCacheNotCopied"),
        (.stateFileNotWritten, "stateFileNotWritten"),
    ]

    // spectra-scenario: telemetry-transparency / Reporting a switch
    /// 驗證切換只送出結果、每一種紀錄的筆數與耗時，沒有 checksum、姓名與訂單編號
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test
    func telemetryValues_切換完成_只有結果筆數與耗時() async throws {
        // Given
        let device = try MigrationTestDevice(
            inserting: [
                MigrationTestDevice.makeOrderRecord(),
                CategoryRecord(name: "Snacks"),
            ]
        )

        // When
        let launch = await device.launchSharedBuild()

        // Then
        #expect(
            device.switchSummaries.map(\.telemetryValues) == [
                [
                    "outcome": "switched",
                    "durationSeconds": "0",
                    "records.order": "1",
                    "records.category": "1",
                    "records.paymentMethod": "0",
                    "records.orderSource": "0",
                    "records.reconciliationStatus": "0",
                    "records.feeItem": "0",
                    "records.campaign": "0",
                    "records.campaignReminderLink": "0",
                ],
            ]
        )
        try await launch.terminate()
        try device.remove()
    }

    /// 驗證每一種原因都對應到自己的代碼，沒有做到比對時不送出筆數
    ///
    /// - Parameters:
    ///   - failure: 沒有切換的原因，已經切換時為 `nil`
    ///   - code: 預期的代碼
    @Test(arguments: MigrationSwitchSummaryTests.failures)
    func telemetryValues_各種原因_對應到自己的代碼(failure: SwitchFailure?, code: String) {
        // When
        let summary = MigrationSwitchSummary(failure: failure, recordCounts: [:], duration: 4.5)

        // Then
        #expect(summary.telemetryValues == ["outcome": code, "durationSeconds": "5"])
    }
}
