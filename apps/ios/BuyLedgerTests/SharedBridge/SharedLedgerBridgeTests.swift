//
//  SharedLedgerBridgeTests.swift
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

/// Swift 端讀取共用帳本與記錄切換的單元測試，每個入口至少呼叫一次
struct SharedLedgerBridgeTests {

    // spectra-scenario: kmp-shared-module / Calling every accessor on iOS
    /// 驗證訂單讀得回相同的內容
    ///
    /// - Throws: 呼叫共用物件失敗時丟出錯誤
    @Test
    func orderLedger_已有一筆訂單_讀回相同的內容() async throws {
        try await SharedLedgerTestSupport.withLedger { environment in
            // Given
            let ledger = KotlinReference(environment.object.orderLedger())
            let order = SharedData.RawOrder.fixture(id: "A1")
            try await putOrder(order, photos: [], in: environment)

            // When
            let fetchedOrders = try await ledger.object.fetchOrders()

            // Then
            guard case .loaded(let orders) = fetchedOrders.sealedType() else {
                Issue.record("讀不到剛寫入的訂單：\(fetchedOrders)")
                return
            }
            #expect(orders.value.orders == [order])
        }
    }

    /// 驗證開團與行事曆提醒讀得回相同的內容
    ///
    /// - Throws: 呼叫共用物件失敗時丟出錯誤
    @Test
    func campaignLedger_已有開團與提醒_讀回相同的內容() async throws {
        try await SharedLedgerTestSupport.withLedger { environment in
            // Given
            let ledger = KotlinReference(environment.object.campaignLedger())
            let writer = SharedContentTestWriter(environment: environment)
            let campaign = SharedData.RawCampaign(
                id: "C1",
                name: "Spring",
                openDateEpochMillis: 1_000,
                closeDateEpochMillis: nil,
                status: "ongoing",
                settledDateEpochMillis: nil,
                notes: ""
            )
            let link = SharedData.RawReminderLink(
                campaignId: "C1",
                eventIdentifier: "event-1",
                reminderEpochMillis: 5_000
            )
            let campaignInput = KotlinReference(campaign)
            let linkInput = KotlinReference(link)
            try await writer.write { writer in
                try await writer.object.putCampaign(campaign: campaignInput.object)
            }
            try await writer.write { writer in
                try await writer.object.putReminderLink(link: linkInput.object)
            }

            // When
            let fetchedCampaigns = try await ledger.object.fetchCampaigns()
            let fetchedLinks = try await ledger.object.fetchReminderLinks()

            // Then
            guard case .loaded(let campaigns) = fetchedCampaigns.sealedType(),
                  case .loaded(let links) = fetchedLinks.sealedType() else {
                Issue.record("有一個操作的結果不是預期的種類")
                return
            }
            #expect(campaigns.value.campaigns == [campaign])
            #expect(links.value.links == [link])
        }
    }

    /// 驗證整份主檔目錄與使用付款方式的訂單筆數都讀得到
    ///
    /// - Throws: 呼叫共用物件失敗時丟出錯誤
    @Test
    func lookupLedger_已有主檔_讀回目錄與使用筆數() async throws {
        try await SharedLedgerTestSupport.withLedger { environment in
            // Given
            let ledger = KotlinReference(environment.object.lookupLedger())
            let writer = SharedContentTestWriter(environment: environment)
            let feeItem = SharedData.RawFeeItem(
                name: "Fee",
                calculation: "rate",
                rateBase: "chargedAmount",
                rounding: "unrounded",
                defaultValue: "0.015",
                appliesToNewOrders: true
            )
            let paymentMethod = SharedData.RawPaymentMethod(
                name: "Card",
                isCardless: false,
                isBankTransfer: true
            )
            try await writer.write { try await $0.object.putCategory(name: "Bag") }
            let feeItemInput = KotlinReference(feeItem)
            let methodInput = KotlinReference(paymentMethod)
            try await writer.write { try await $0.object.putFeeItem(feeItem: feeItemInput.object) }
            try await writer.write {
                try await $0.object.putPaymentMethod(paymentMethod: methodInput.object)
            }

            // When
            let read = try await ledger.object.fetchCatalog()
            let counted = try await ledger.object.countOrders(paymentMethod: "Card")

            // Then
            guard case .counted(let count) = counted.sealedType() else {
                Issue.record("沒有取得使用筆數：\(counted)")
                return
            }
            #expect(read.failures.isEmpty)
            #expect(read.catalog.categories == ["Bag"])
            #expect(read.catalog.feeItems == [feeItem])
            #expect(read.catalog.paymentMethods == [paymentMethod])
            #expect(count.value.count == 0)
        }
    }

    /// 驗證快照不受之後的寫入影響，照片檔不見時指出訂單
    ///
    /// - Throws: 呼叫共用物件或存取檔案失敗時丟出錯誤
    @Test
    func ledgerInspector_照片檔不見_指出訂單() async throws {
        try await SharedLedgerTestSupport.withLedger { environment in
            // Given
            let photoReader = KotlinReference(
                makeLedgerPhotoReader(environment: environment.object)
            )
            let inspector = KotlinReference(environment.object.ledgerInspector())
            try await putOrder(.fixture(id: "A1"), photos: [Data([1, 2, 3])], in: environment)
            guard case .loaded(let loaded) = try await inspector.object.takeSnapshot().sealedType(),
                  case .loaded(let photos) = try await photoReader.object
                      .readPhotoPaths(orderId: "A1")
                      .sealedType() else {
                Issue.record("讀不到剛寫入的訂單")
                return
            }
            let snapshot = loaded.value.snapshot
            let storedPhotoPath = try #require(photos.value.paths.first)
            try await putOrder(.fixture(id: "A2"), photos: [], in: environment)

            // When
            let intact = try await inspector.object.checkPhotos(snapshot: snapshot, check: .CONTENT)
            try FileManager.default.removeItem(atPath: storedPhotoPath)
            let damaged = try await inspector.object.checkPhotos(snapshot: snapshot, check: .SIZE)
            let report = try await inspector.object.report(snapshot: snapshot, damagedPhotos: [])
            let quickCheck = try await inspector.object.quickCheck()

            // Then
            guard case .checked(let intactCheck) = intact.sealedType(),
                  case .checked(let damagedCheck) = damaged.sealedType() else {
                Issue.record("有一個操作的結果不是預期的種類")
                return
            }
            #expect(intactCheck.value.damagedPhotos.isEmpty)
            #expect(damagedCheck.value.damagedPhotos.map(\.orderId) == ["A1"])
            #expect(snapshot.orderCount == 1)
            #expect(!snapshot.fieldHashes(entity: "order", key: "A1").isEmpty)
            #expect(report.checksum != nil)
            #expect(report.records.map(\.key) == ["A1"])
            #expect(quickCheck == .PASSED)
        }
    }

    /// 驗證比對、切換、退役與改回的紀錄都能從遷移狀態讀回
    ///
    /// - Throws: 寫入種子或呼叫共用物件失敗時丟出錯誤
    @Test
    func primarySwitchJournal_匯入完成_遷移狀態讀得到每一項() async throws {
        try await SharedLedgerTestSupport.withLedger { environment in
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
        try await SharedLedgerTestSupport.withLedger { environment in
            // Given
            let journal = KotlinReference(environment.object.primarySwitchJournal())
            let retirement = SharedMigration.LegacyStoreRetirement(
                writeBackStoppedAtEpochMillis: 2_000,
                legacyStoreRetiredAtEpochMillis: 2_000,
                legacyDataThroughEpochMillis: 2_000
            )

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

    /// 驗證幣別清單的快取可以由 Swift 取代並讀回
    ///
    /// - Throws: 呼叫共用物件失敗時丟出錯誤
    @Test
    func currencyLedger_取代快取_讀回代碼與更新時間() async throws {
        try await SharedLedgerTestSupport.withLedger { environment in
            // Given
            let ledger = KotlinReference(environment.object.currencyLedger())

            // When
            let written = try await ledger.object.replaceAll(
                codes: ["USD", "JPY"],
                updatedAtEpochMillis: 1_001
            )
            let read = try await ledger.object.fetch()

            // Then
            guard case .completed = written.sealedType(),
                  case .loaded(let loaded) = read.sealedType() else {
                Issue.record("快取沒有寫入或讀不回來：\(written)、\(read)")
                return
            }
            #expect(loaded.value.codes == ["JPY", "USD"])
            #expect(loaded.value.updatedAtEpochMillis == 1_001)
        }
    }

    // spectra-scenario: swift-export-interop / A shared operation fails
    /// 驗證資料庫沒有開啟時以結果回報，不會丟出錯誤或終止
    ///
    /// - Throws: 呼叫共用物件或刪除目錄失敗時丟出錯誤
    @Test
    func orderLedger_資料庫沒有開啟_回傳無法使用() async throws {
        // Given
        let directory = try TemporaryLedgerDirectory()
        let environment = SharedLedgerTestSupport.makeEnvironment(in: directory)

        // When
        let result = try await environment.orderLedger().fetchOrders()

        // Then
        guard case .failed(let failed) = result.sealedType() else {
            Issue.record("沒有開啟資料庫卻讀取成功")
            return
        }
        #expect(failed.value.failure.diagnosticCode == "databaseUnavailable")
        try await environment.close()
        try directory.remove()
    }
}

// MARK: - Private Method

private extension SharedLedgerBridgeTests {

    /// 放進一筆訂單與它的照片
    ///
    /// - Parameters:
    ///   - order: 共用模組的訂單，不含照片
    ///   - photos: 依顯示順序的照片內容
    ///   - environment: 資料庫已經開啟的共用物件
    /// - Throws: 寫不出照片暫存檔，或內容沒有寫入時丟出錯誤
    func putOrder(
        _ order: SharedData.RawOrder,
        photos: [Data],
        in environment: KotlinReference<SharedEnvironment>
    ) async throws {
        let directoryURL = URL(filePath: environment.object.photoStagingDirectory())
        let stagedPhotoPaths = try photos.map { photo in
            let fileURL = directoryURL.appending(path: UUID().uuidString)
            try photo.write(to: fileURL)
            return fileURL.path
        }
        let orderInput = KotlinReference(order)
        try await SharedContentTestWriter(environment: environment).write { writer in
            try await writer.object.putOrder(
                order: orderInput.object,
                stagedPhotoPaths: stagedPhotoPaths
            )
        }
    }
}
