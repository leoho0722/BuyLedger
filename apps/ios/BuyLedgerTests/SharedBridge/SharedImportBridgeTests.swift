//
//  SharedImportBridgeTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/24.
//

import BuyLedgerShared
import BuyLedgerSharedData
import BuyLedgerSharedDebugSupport
import BuyLedgerSharedMigration
import Foundation
import Testing

@testable import BuyLedger

/// Swift 端逐步匯入帳本、更新遷移紀錄與記錄切換的單元測試，每個入口至少呼叫一次
struct SharedImportBridgeTests {

    /// 驗證每一種紀錄都能交付並寫入，和來源的雜湊不同時清空帳本，並留下掃描到的問題
    ///
    /// - Throws: 呼叫共用物件或存取檔案失敗時丟出錯誤
    @Test
    func legacyImportSession_交付每一種紀錄_和來源不同時不保留() async throws {
        try await SharedTestLedger().withEnvironment { environment in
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

    /// 驗證可以記錄問題，匯入還沒完成時不清理照片
    ///
    /// - Throws: 呼叫共用物件失敗時丟出錯誤
    @Test
    func migrationLedger_更新遷移紀錄_狀態讀得到() async throws {
        try await SharedTestLedger().withEnvironment { environment in
            // Given
            let ledger = KotlinReference(environment.object.migrationLedger())
            let session = KotlinReference(environment.object.makeLegacyImportSession())
            _ = try await session.object.begin()
            _ = try await session.object.abort(reason: .EXPORT)
            let finding = SharedMigration.MigrationFinding(
                code: "migrationStateMissing",
                entity: "",
                reference: "",
                detail: ""
            )

            // When
            let isAdded = try await ledger.object.addIssues(findings: [finding])
            let isCleaned = try await ledger.object.cleanUpPhotos()

            // Then
            let status = try await ledger.object.status()
            #expect(isAdded)
            #expect(!isCleaned)
            #expect(status?.importConsecutiveFailures == 1)
            #expect(status?.issues.map(\.code) == ["migrationStateMissing"])
        }
    }

    // spectra-scenario: legacy-store-import / Moving aside without opening the old database
    /// 驗證不開啟舊檔的移開建立空的共用資料庫，原本的問題不帶過來，只記下遷移紀錄遺失
    ///
    /// - Throws: 呼叫共用物件失敗時丟出錯誤
    @Test("不開啟舊檔移開之後，新的資料庫只記下遷移紀錄遺失")
    func moveAsideWithoutOpening_已有問題紀錄_新的資料庫只記遺失() async throws {
        try await SharedTestLedger().withEnvironment { environment in
            // Given
            let ledger = KotlinReference(environment.object.migrationLedger())
            let reset = KotlinReference(environment.object.ledgerReset())
            let finding = SharedMigration.MigrationFinding(
                code: "migrationStateMissing",
                entity: "",
                reference: "",
                detail: ""
            )
            // 匯入開始之後才有遷移狀態
            _ = try await environment.object.makeLegacyImportSession().begin()
            let isAdded = try await ledger.object.addIssues(findings: [finding])

            // When
            let result = try await reset.object.moveAsideWithoutOpening(
                targetName: "moved",
                retirement: nil
            )

            // Then
            let status = try await ledger.object.status()
            #expect(isAdded)
            #expect(result == .MOVED)
            #expect(status?.issues.map(\.code) == ["migrationMetaLost"])
            #expect(status?.issues.map(\.reference) == ["moved"])
        }
    }

    /// 驗證比對、切換、退役與改回的紀錄都能從遷移狀態讀回
    ///
    /// - Throws: 寫入種子或呼叫共用物件失敗時丟出錯誤
    @Test
    func primarySwitchJournal_匯入完成_遷移狀態讀得到每一項() async throws {
        try await SharedTestLedger().withEnvironment { environment in
            // Given
            let journal = KotlinReference(environment.object.primarySwitchJournal())
            let ledger = KotlinReference(environment.object.migrationLedger())
            let finding = SharedMigration.MigrationFinding(
                code: "shadowRecordMismatch",
                entity: "order",
                reference: "A1",
                detail: "chargedAmount"
            )
            let retirement = SharedMigration.LegacyStoreRetirement(
                writeBackStoppedAtEpochMillis: 1_800_000_000_000,
                legacyStoreRetiredAtEpochMillis: 1_800_000_000_000,
                legacyDataThroughEpochMillis: 1_750_000_000_000
            )
            // 種子會記為已經匯入
            _ = try await seedLedger(environment: environment.object, profile: .MINIMAL_ORDERS)

            // When
            let isComparisonRecorded = try await journal.object.recordComparison(
                outcome: .MISMATCHED,
                findings: [finding]
            )
            let comparedStatus = try #require(try await ledger.object.status())
            let isSwitchRecorded = try await journal.object.recordSwitch(
                switchedAtEpochMillis: 1_800_000_000_000,
                checksum: "0123",
                retirement: retirement,
                findings: []
            )
            let isLandingRecorded = try await journal.object.recordLanding(
                landedAtEpochMillis: 1_900_000_000_000
            )
            let finalStatus = try #require(try await ledger.object.status())

            // Then
            #expect(isComparisonRecorded)
            #expect(isSwitchRecorded)
            #expect(isLandingRecorded)
            #expect(comparedStatus.isRebuildPending)
            #expect(comparedStatus.issues.map(\.code) == ["shadowRecordMismatch"])
            #expect(finalStatus.primarySwitchedAtEpochMillis == 1_800_000_000_000)
            #expect(finalStatus.retirement == retirement)
            #expect(finalStatus.landedAtEpochMillis == 1_900_000_000_000)
            #expect(finalStatus.unfinishedLanding == nil)
        }
    }

    /// 驗證匯入沒有完成時不記錄切換與退役
    ///
    /// - Throws: 呼叫共用物件失敗時丟出錯誤
    @Test
    func primarySwitchJournal_匯入沒有完成_不記錄切換() async throws {
        try await SharedTestLedger().withEnvironment { environment in
            // Given
            let journal = KotlinReference(environment.object.primarySwitchJournal())
            let retirement = SharedMigration.LegacyStoreRetirement(
                writeBackStoppedAtEpochMillis: 2_000,
                legacyStoreRetiredAtEpochMillis: 2_000,
                legacyDataThroughEpochMillis: 2_000
            )
            // 匯入開始之後才有遷移狀態
            _ = try await environment.object.makeLegacyImportSession().begin()

            // When
            let isRecorded = try await journal.object.recordSwitch(
                switchedAtEpochMillis: 2_000,
                checksum: nil,
                retirement: retirement,
                findings: []
            )
            let status = try #require(try await environment.object.migrationLedger().status())

            // Then
            #expect(!isRecorded)
            #expect(status.primarySwitchedAtEpochMillis == nil)
            #expect(status.retirement == nil)
        }
    }

    // spectra-scenario: kmp-shared-module / Calling every accessor on iOS
    /// 驗證遷移用的三個物件都取得到，匯入中途放棄後資料庫裡沒有資料
    ///
    /// - Throws: 呼叫共用物件或刪除目錄失敗時丟出錯誤
    @Test
    func sharedEnvironment_遷移物件_可以開啟匯入與放棄() async throws {
        // Given
        let directory = try TemporaryLedgerDirectory()
        let environment = SharedLedgerTestSupport().makeEnvironment(in: directory)
        let ledger = environment.migrationLedger()
        let session = environment.makeLegacyImportSession()

        // When
        let resultBeforeImport = try await ledger.open()
        let beginOutcome = try await session.begin()
        let stepOutcome = try await session.appendCampaigns(
            campaigns: [
                SharedData.RawCampaign(
                    id: "C1",
                    name: "Spring",
                    openDateEpochMillis: 1_000,
                    closeDateEpochMillis: nil,
                    status: "ongoing",
                    settledDateEpochMillis: nil,
                    notes: ""
                ),
            ]
        )
        let abortOutcome = try await session.abort(reason: .EXPORT)
        let status = try #require(try await ledger.status())
        let moveResult = try await environment.ledgerReset().moveAside(
            targetName: "moved",
            retirement: nil
        )

        // Then
        guard case .missing = resultBeforeImport.sealedType() else {
            Issue.record("還沒有匯入卻開啟了共用資料庫")
            return
        }
        #expect(beginOutcome == nil)
        #expect(stepOutcome == nil)
        #expect(abortOutcome == .EXPORT_FAILED)
        #expect(status.importLastOutcome == .EXPORT_FAILED)
        #expect(status.importConsecutiveFailures == 1)
        #expect(status.recordCounts.campaigns == 0)
        #expect(moveResult == .MOVED)
        try await environment.close()
        try directory.remove()
    }

    /// 驗證沒有共用資料庫時可以建立空的，並記下沒有 SwiftData 資料與選擇以空白開始的時間
    ///
    /// - Throws: 呼叫共用物件或刪除目錄失敗時丟出錯誤
    @Test
    func sharedEnvironment_建立空白帳本_記下兩種開始方式() async throws {
        // Given
        let directory = try TemporaryLedgerDirectory()
        let environment = SharedLedgerTestSupport().makeEnvironment(in: directory)
        let ledger = environment.migrationLedger()

        // When
        let isOpen = try await ledger.openOrCreate()
        let emptyStatus = try #require(try await ledger.status())
        let isAbsenceRecorded = try await ledger.markLegacyStoreAbsent()
        let isStartRecorded = try await ledger.markStartedEmpty()
        let status = try #require(try await ledger.status())

        // Then
        #expect(isOpen)
        #expect(emptyStatus.legacyStoreAbsentAtEpochMillis == nil)
        #expect(emptyStatus.startedEmptyAtEpochMillis == nil)
        #expect(isAbsenceRecorded)
        #expect(isStartRecorded)
        #expect(status.legacyStoreAbsentAtEpochMillis != nil)
        #expect(status.startedEmptyAtEpochMillis != nil)
        #expect(status.recordCounts.orders == 0)
        try await environment.close()
        try directory.remove()
    }
}
