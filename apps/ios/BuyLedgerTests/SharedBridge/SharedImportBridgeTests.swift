//
//  SharedImportBridgeTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/24.
//

import BuyLedgerShared
import BuyLedgerSharedData
import BuyLedgerSharedMigration
import Foundation
import Testing

@testable import BuyLedger

/// Swift 端逐步匯入帳本與更新遷移紀錄的單元測試，每個入口至少呼叫一次
struct SharedImportBridgeTests {

    /// 驗證每一種紀錄都能交付並寫入，和來源的雜湊不同時清空帳本，並留下掃描到的問題
    ///
    /// - Throws: 呼叫共用物件或存取檔案失敗時丟出錯誤
    @Test
    func legacyImportSession_交付每一種紀錄_和來源不同時不保留() async throws {
        try await SharedLedgerTestSupport.withLedger { environment in
            // Given
            let session = KotlinReference(environment.object.makeLegacyImportSession())
            let stagingURL = URL(filePath: session.object.photoStagingDirectory)
                .appending(path: "photo")
            let finding = SharedMigration.MigrationFinding(
                code: "missingReference",
                entity: "order",
                reference: "A1",
                detail: "paymentMethod"
            )

            // When
            let steps = [
                try await session.object.begin(),
                try await session.object.addFindings(findings: [finding]),
                try await session.object.appendReferenceData(
                    categories: ["衣服"],
                    paymentMethods: [
                        SharedData.RawPaymentMethod(
                            name: "轉帳",
                            isCardless: false,
                            isBankTransfer: true
                        ),
                    ],
                    orderSources: [
                        SharedData.RawOrderSource(name: "官網", fees: [], acceptedPaymentMethods: []),
                    ],
                    reconciliationStatuses: ["待對帳"]
                ),
                try await session.object.appendFeeItems(
                    feeItems: [
                        SharedData.RawFeeItem(
                            name: "稅金",
                            calculation: "rate",
                            rateBase: "chargedAmount",
                            rounding: "unrounded",
                            defaultValue: "0.05",
                            appliesToNewOrders: false
                        ),
                    ]
                ),
                try await session.object.appendCampaigns(
                    campaigns: [
                        SharedData.RawCampaign(
                            id: "C1",
                            name: "四月團",
                            openDateEpochMillis: 1_000,
                            closeDateEpochMillis: nil,
                            status: "ongoing",
                            settledDateEpochMillis: nil,
                            notes: ""
                        ),
                    ]
                ),
                try await session.object.appendReminderLinks(
                    links: [
                        SharedData.RawReminderLink(
                            campaignId: "C1",
                            eventIdentifier: "E1",
                            reminderEpochMillis: 1_000
                        ),
                    ]
                ),
                try await session.object.appendOrders(orders: [.fixture(id: "A1")]),
            ]
            try Data([1, 2, 3]).write(to: stagingURL)
            let photoStep = try await session.object.appendPhoto(
                orderId: "A1",
                position: 0,
                stagingPath: stagingURL.path
            )
            let outcome = try await session.object.finish(
                source: SharedMigration.ImportSource(checksum: "", entities: [], records: []),
                appVersion: "2.7.0 (1)"
            )

            // Then
            let status = try await environment.object.migrationLedger().status()
            #expect(steps == Array(repeating: nil, count: 7))
            #expect(photoStep == nil)
            #expect(outcome == .CHECKSUM_MISMATCH)
            #expect(status?.recordCounts.orders == 0)
            #expect(status?.issues.contains { $0.code == "missingReference" } == true)
        }
    }

    /// 驗證可以記錄問題、把連續失敗的次數歸零，匯入還沒完成時不清理照片
    ///
    /// - Throws: 呼叫共用物件失敗時丟出錯誤
    @Test
    func migrationLedger_更新遷移紀錄_狀態讀得到() async throws {
        try await SharedLedgerTestSupport.withLedger { environment in
            // Given
            let ledger = KotlinReference(environment.object.migrationLedger())
            let session = KotlinReference(environment.object.makeLegacyImportSession())
            _ = try await session.object.abort(reason: .EXPORT)
            let failureCount = try await ledger.object.status()?.importConsecutiveFailures
            let finding = SharedMigration.MigrationFinding(
                code: "migrationStateMissing",
                entity: "",
                reference: "",
                detail: ""
            )

            // When
            let isAdded = try await ledger.object.addIssues(findings: [finding])
            let isReset = try await ledger.object.resetImportFailures()
            let isCleaned = try await ledger.object.cleanUpPhotos()

            // Then
            let status = try await ledger.object.status()
            #expect(failureCount == 1)
            #expect(isAdded)
            #expect(isReset)
            #expect(!isCleaned)
            #expect(status?.importConsecutiveFailures == 0)
            #expect(status?.issues.map(\.code) == ["migrationStateMissing"])
        }
    }

    // spectra-scenario: legacy-store-import / Moving aside without opening the old database
    /// 驗證不開啟舊檔的移開建立空的共用資料庫，原本的問題不帶過來，只記下遷移紀錄遺失
    ///
    /// - Throws: 呼叫共用物件失敗時丟出錯誤
    @Test("不開啟舊檔移開之後，新的資料庫只記下遷移紀錄遺失")
    func moveAsideWithoutOpening_已有問題紀錄_新的資料庫只記遺失() async throws {
        try await SharedLedgerTestSupport.withLedger { environment in
            // Given
            let ledger = KotlinReference(environment.object.migrationLedger())
            let reset = KotlinReference(environment.object.ledgerReset())
            let finding = SharedMigration.MigrationFinding(
                code: "migrationStateMissing",
                entity: "",
                reference: "",
                detail: ""
            )
            let isAdded = try await ledger.object.addIssues(findings: [finding])

            // When
            let result = try await reset.object.moveAsideWithoutOpening(targetName: "moved")

            // Then
            let status = try await ledger.object.status()
            #expect(isAdded)
            #expect(result == .MOVED)
            #expect(status?.issues.map(\.code) == ["migrationMetaLost"])
            #expect(status?.issues.map(\.reference) == ["moved"])
        }
    }
}
