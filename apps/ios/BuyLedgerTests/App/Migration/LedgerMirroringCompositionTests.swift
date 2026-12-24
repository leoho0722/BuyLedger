//
//  LedgerMirroringCompositionTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/24.
//

import BuyLedgerShared
import BuyLedgerSharedMigration
import ComposableArchitecture
import Foundation
import Testing

@testable import BuyLedger

/// 正式的 Service 注入 `ledgerMirroring` 之後，在兩個資料庫執行寫入的單元測試
struct LedgerMirroringCompositionTests {

    /// 驗證注入後三個 Service 的寫入都進到共用資料庫並寫回 SwiftData，也記下寫入次數
    ///
    /// - Throws: 建立裝置、寫入、關閉共用資料庫或刪除目錄失敗時丟出錯誤
    @Test(.timeLimit(.minutes(1)))
    func liveValue_已注入_三個Service都寫入共用資料庫並寫回() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [], isStoredInMemoryOnly: true)
        let assembly = device.makeAssembly(buildPrimaryStore: .shared, requiresWriteBack: true)
        let environment = KotlinReference(assembly.environment)
        let runtime = assembly.makeRuntime()
        await runtime.service.finishPreparing()
        #expect(runtime.mirroring.coordinator.primaryStore == .shared)
        let (orders, campaigns, lookups) = withDependencies {
            $0.ledgerMirroring = runtime.mirroring
            $0.sharedEnvironment = environment
            $0.uuid = .incrementing
        } operation: {
            (OrderService.liveValue, CampaignService.liveValue, LookupService.liveValue)
        }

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
    /// 驗證切換之後三個 Service 的讀取都只來自共用資料庫，不讀取 SwiftData
    ///
    /// - Throws: 建立裝置、讀寫、關閉共用資料庫或刪除目錄失敗時丟出錯誤
    @Test("切換之後的讀取只來自共用資料庫", .timeLimit(.minutes(1)))
    func liveValue_切換之後讀取_只使用共用資料庫() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [], isStoredInMemoryOnly: true)
        let assembly = device.makeAssembly(buildPrimaryStore: .shared, requiresWriteBack: true)
        let environment = KotlinReference(assembly.environment)
        let runtime = assembly.makeRuntime()
        await runtime.service.finishPreparing()
        let database = LegacyDatabaseSpy(device.makeDatabase())
        let (orders, campaigns, lookups) = withDependencies {
            $0.buyLedgerDatabase = database
            $0.ledgerMirroring = runtime.mirroring
            $0.sharedEnvironment = environment
            $0.uuid = .incrementing
        } operation: {
            (OrderService.liveValue, CampaignService.liveValue, LookupService.liveValue)
        }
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

        // Then
        #expect(orderIDs == ["A1"])
        #expect(photos == [photo])
        #expect(campaignIDs == ["C1"])
        #expect(reminderLinks == ["C1": link])
        #expect(paymentMethods == ["轉帳"])
        #expect(orderCount == 1)
        #expect(database.readCount == 0)
        #expect(database.writeCount == 0)
        try await environment.object.close()
        try device.remove()
    }
}
