//
//  LedgerMirroringCompositionTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/24.
//

import BuyLedgerShared
import BuyLedgerSharedMigration
import Foundation
import SwiftData
import Testing

@testable import BuyLedger

/// 以正式組裝的 `LedgerMirroring` 寫入共用資料庫的單元測試，涵蓋寫回 SwiftData 與切換之後的讀取
struct LedgerMirroringCompositionTests {

    /// 驗證訂單、開團與主檔的寫入都進到共用資料庫並寫回 SwiftData，也記下寫入次數
    ///
    /// - Throws: 建立裝置、寫入、關閉共用資料庫或刪除目錄失敗時丟出錯誤
    @Test(.timeLimit(.minutes(1)))
    func writeRunner_三種帳本寫入_都寫入共用資料庫並寫回() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [], isStoredInMemoryOnly: true)
        let assembly = device.makeAssembly(buildPrimaryStore: .shared, requiresWriteBack: true)
        let environment = KotlinReference(assembly.environment)
        let runtime = assembly.makeRuntime()
        await runtime.service.finishPreparing()
        #expect(runtime.mirroring.coordinator.primaryStore == .shared)
        let (orders, campaigns, lookups) = makeServices(environment, mirroring: runtime.mirroring)

        // When
        try await orders.upsertOrder(
            OrderServiceTestSupport.makeOrder(id: "A1", photos: [Data([1])])
        )
        try await campaigns.saveCampaign(.fixture(id: "C1", name: "四月團"))
        _ = try await lookups.addItem(.category, LookupItemAddition(name: "衣服", flags: .none))
        await runtime.service.waitUntilIdle()

        // Then
        let report = try #require(await runtime.service.refreshedStatus().report)
        let status = try await environment.object.migrationLedger().status()
        #expect(report.legacyRecordCounts?[.order] == 1)
        #expect(report.legacyRecordCounts?[.campaign] == 1)
        #expect(report.legacyRecordCounts?[.category] == 1)
        #expect(report.ledger.status?.recordCounts == report.legacyRecordCounts)
        #expect(report.ledger.status?.issues == [])
        #expect(status?.shadow.writeCount == 3)
        #expect(runtime.mirroring.coordinator.suspicion == nil)
        try await environment.object.close()
        try device.remove()
    }

    // spectra-scenario: primary-store-switch / Reading after the switch
    /// 驗證切換之後訂單、開團與主檔的讀取都只來自共用資料庫，SwiftData 沒有這些資料
    ///
    /// - Throws: 建立裝置、讀寫、關閉共用資料庫或刪除目錄失敗時丟出錯誤
    @Test("切換之後的讀取只來自共用資料庫", .timeLimit(.minutes(1)))
    func fetch_切換之後讀取_只使用共用資料庫() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [], isStoredInMemoryOnly: true)
        let assembly = device.makeAssembly(buildPrimaryStore: .shared, requiresWriteBack: true)
        let environment = KotlinReference(assembly.environment)
        let runtime = assembly.makeRuntime()
        await runtime.service.finishPreparing()
        let (orders, campaigns, lookups) = makeServices(environment, mirroring: runtime.mirroring)
        // 停在快照時，之後的寫入都不會寫回，SwiftData 仍是空的
        _ = await runtime.mirroring.coordinator.takeSnapshot {}
        _ = try await lookups.addItem(
            .paymentMethod,
            LookupItemAddition(name: "轉帳", flags: .none)
        )
        try await campaigns.saveCampaign(.fixture(id: "C1", name: "四月團"))
        let link = CampaignReminderLink(
            eventIdentifier: "E1",
            reminderTimestamp: Date(timeIntervalSince1970: 100)
        )
        try await campaigns.saveReminderLink("C1", link)
        let photo = Data([1])
        try await orders.upsertOrderPersistingPhotos(
            .fixture(id: "A1", paymentMethod: "轉帳", photos: [photo])
        )

        // When
        let orderIDs = try await orders.fetchOrders().map(\.id)
        let photos = try await orders.fetchOrderPhotos("A1")
        let campaignIDs = try await campaigns.fetchCampaigns().map(\.id)
        let reminderLinks = try await campaigns.fetchReminderLinks()
        let paymentMethods = await lookups.fetchCatalog().catalog.paymentMethods.map(\.name)
        let orderCount = try await lookups.countOrders("轉帳")
        let legacyRecordCount = try await countLegacyRecords(in: device.makeDatabase())

        // Then
        #expect(orderIDs == ["A1"])
        #expect(photos == [photo])
        #expect(campaignIDs == ["C1"])
        #expect(reminderLinks == ["C1": link])
        #expect(paymentMethods == ["轉帳"])
        #expect(orderCount == 1)
        #expect(legacyRecordCount == 0)
        try await environment.object.close()
        try device.remove()
    }
}

// MARK: - Private Method

private extension LedgerMirroringCompositionTests {

    /// 建立經由正式組裝的方式寫入共用資料庫的三個 Service
    ///
    /// - Parameters:
    ///   - environment: 共用物件
    ///   - mirroring: 正式組裝的寫入方式
    /// - Returns: 訂單、開團與主檔的 Service
    func makeServices(
        _ environment: KotlinReference<SharedEnvironment>,
        mirroring: LedgerMirroring
    ) -> (orders: OrderService, campaigns: CampaignService, lookups: LookupService) {
        let identifiers = UUIDSequence()
        let orders = SharedOrderTestAccess(
            environment: environment,
            makeUUID: { identifiers.next() },
            writeRunner: mirroring.writeRunner,
            requestPhotoRepair: mirroring.requestPhotoRepair
        )
        let campaigns = SharedCampaignTestAccess(
            environment: environment,
            writeRunner: mirroring.writeRunner
        )
        let lookups = SharedLookupTestAccess(
            environment: environment,
            writeRunner: mirroring.writeRunner
        )
        return (orders.service, campaigns.service, lookups.service)
    }

    /// 計算 SwiftData 裡的訂單、開團、開團提醒與付款方式
    ///
    /// - Parameter database: 要讀取的資料庫
    /// - Returns: 四種紀錄的總筆數
    /// - Throws: 讀取失敗時丟出 `PersistenceError`
    func countLegacyRecords(in database: any BuyLedgerDatabaseProtocol) async throws -> Int {
        try await database.read { context throws(PersistenceError) in
            try PersistenceError.mapFetch {
                try context.fetchCount(FetchDescriptor<OrderRecord>())
                    + context.fetchCount(FetchDescriptor<CampaignRecord>())
                    + context.fetchCount(FetchDescriptor<CampaignReminderRecord>())
                    + context.fetchCount(FetchDescriptor<PaymentMethodRecord>())
            }
        }
    }
}
