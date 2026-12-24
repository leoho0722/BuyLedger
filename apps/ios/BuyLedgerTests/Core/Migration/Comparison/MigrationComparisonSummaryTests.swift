//
//  MigrationComparisonSummaryTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/24.
//

import Foundation
import Testing

@testable import BuyLedger

/// `MigrationComparisonSummary` 的單元測試
struct MigrationComparisonSummaryTests {

    // spectra-scenario: telemetry-transparency / Reporting a mismatch
    /// 驗證訂單不同的比對只送出規定的欄位，沒有訂單編號與客戶姓名
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test
    func telemetryValues_訂單不同_只有規定的欄位() async throws {
        // Given
        let device = try MigrationTestDevice(
            inserting: [
                CategoryRecord(name: "Snacks"),
                MigrationTestDevice.makeOrderRecord(customerName: "Wang Xiaoming"),
            ]
        )
        try await device.launchAfterImport().terminate()
        let comparisonTime = MigrationTestDevice.launchTime.addingTimeInterval(3.5 * 86_400)
        let launch = await device.launch(device.makeAssembly(at: comparisonTime))
        let orders = OrderMirror(
            database: device.makeDatabase(),
            mirroring: launch.mirroring,
            makeUUID: { UUID() }
        )
        try await orders.service.createOrder(.fixture(id: "A0002"))
        try await orders.service.createOrder(.fixture(id: "A0003"))
        await launch.operations.coordinator.waitUntilIdle()
        try await AlignmentTestSupport.saveSharedOrders(
            [.fixture(id: "A0001", notes: "只在共用資料庫")],
            in: launch.operations.ledger.environment
        )

        // When
        _ = await launch.perform(.compareStores)

        // Then
        #expect(
            device.comparisonSummaries.map(\.telemetryValues) == [
                [
                    "outcome": "mismatched",
                    "records.category": "1",
                    "records.paymentMethod": "0",
                    "records.orderSource": "0",
                    "records.reconciliationStatus": "0",
                    "records.feeItem": "0",
                    "records.campaign": "0",
                    "records.campaignReminderLink": "0",
                    "records.order": "3",
                    "differingEntities": "order",
                    "shadowDays": "3",
                    "writes": "2",
                    "comparisons": "1",
                    "mismatches": "1",
                    "lostQueues": "0",
                    "formulaChecks": "1",
                    "formulaMismatches": "0",
                ],
            ]
        )
        try await launch.terminate()
        try device.remove()
    }

    /// 驗證每一個統計各自對應到自己的鍵，不同的種類依固定順序各列一次，不認得的種類不列出
    @Test
    func telemetryValues_每個統計都不同_各自對應自己的鍵() {
        // Given
        let result = LedgerComparisonResult(
            outcome: .resultMismatched,
            issues: ["order", "category", "order", "", "unknown"].map { entity in
                MigrationIssue(code: "code", entity: entity, reference: "A0001", detail: "detail")
            }
        )
        let status = SharedLedgerStatus(
            importCompletedAt: nil,
            lastImportOutcome: nil,
            consecutiveImportFailures: 0,
            switchedAt: nil,
            landedAt: nil,
            recordCounts: [.order: 99],
            issues: [],
            shadow: ShadowStatistics(
                startedAt: EpochMilliseconds(0),
                writeCount: 11,
                checkCount: 12,
                mismatchCount: 13,
                queueLostCount: 14
            ),
            formula: FormulaCheckStatistics(checkCount: 15, mismatchCount: 16)
        )

        // When
        let summary = MigrationComparisonSummary(
            result: result,
            recordCounts: [.order: 17],
            status: status,
            at: Date(timeIntervalSince1970: 18 * 86_400)
        )

        // Then
        #expect(
            summary.telemetryValues == [
                "outcome": "resultMismatched",
                "records.order": "17",
                "differingEntities": "category,order",
                "shadowDays": "18",
                "writes": "11",
                "comparisons": "12",
                "mismatches": "13",
                "lostQueues": "14",
                "formulaChecks": "15",
                "formulaMismatches": "16",
            ]
        )
    }

    /// 驗證讀不到共用資料庫的統計時，只有結果與筆數
    @Test
    func telemetryValues_讀不到統計_不列出那些鍵() {
        // Given
        let result = LedgerComparisonResult(outcome: .legacyStoreEmpty, issues: [])

        // When
        let summary = MigrationComparisonSummary(
            result: result,
            recordCounts: [.order: 0],
            status: nil,
            at: MigrationTestDevice.launchTime
        )

        // Then
        #expect(
            summary.telemetryValues == ["outcome": "legacyStoreEmpty", "records.order": "0"]
        )
    }
}
