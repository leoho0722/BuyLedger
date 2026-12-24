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

/// 正式的 Service 依 `ledgerMirroring` 決定要不要在共用資料庫重做寫入的單元測試
struct LedgerMirroringCompositionTests {

    /// 驗證注入後三個 Service 的寫入都進到兩個資料庫，並記下寫入次數
    ///
    /// - Throws: 建立裝置、寫入、關閉共用資料庫或刪除目錄失敗時丟出錯誤
    @Test(.timeLimit(.minutes(1)))
    func liveValue_已注入_三個Service都在兩邊寫入() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [], isStoredInMemoryOnly: true)
        let runtime = device.makeAssembly().makeRuntime()
        await runtime.service.finishPreparing()
        runtime.service.send(.importLegacyStore)
        await runtime.service.waitUntilIdle()
        let (orders, campaigns, lookups) = withDependencies {
            $0.buyLedgerDatabase = device.makeDatabase()
            $0.ledgerMirroring = runtime.mirroring
            $0.uuid = .incrementing
        } operation: {
            (OrderService.liveValue, CampaignService.liveValue, LookupService.liveValue)
        }

        // When
        try await orders.saveOrder(OrderServiceTestSupport.makeOrder(id: "A1", photos: [Data([1])]))
        try await campaigns.saveCampaign(.fixture(id: "C1", name: "四月團"))
        _ = try await lookups.addItem(.category, LookupItemAddition(name: "衣服", flags: .none))
        await runtime.service.waitUntilIdle()

        // Then
        let report = try #require(await runtime.service.refreshedStatus().report)
        let status = try await runtime.mirroring.environment.object.migrationLedger().status()
        #expect(report.legacyRecordCounts?[.order] == 1)
        #expect(report.legacyRecordCounts?[.campaign] == 1)
        #expect(report.legacyRecordCounts?[.category] == 1)
        #expect(report.ledger.status?.recordCounts == report.legacyRecordCounts)
        #expect(report.ledger.status?.issues == [])
        #expect(status?.shadow.writeCount == 3)
        #expect(status?.shadow.checkCount == 0)
        try await runtime.mirroring.environment.object.close()
        try device.remove()
    }

    /// 驗證沒有注入時每個 Service 都回報問題，寫入仍存進 SwiftData
    ///
    /// - Throws: 讀寫 SwiftData 失敗時丟出錯誤
    @Test
    func liveValue_沒有注入_回報問題並只寫SwiftData() async throws {
        // Given
        let database = BuyLedgerDatabaseTestSupport.makeInMemoryDatabase()

        // When
        try await withDependencies {
            $0.buyLedgerDatabase = database
            $0.ledgerMirroring = nil
            $0.uuid = .incrementing
        } operation: {
            try await withKnownIssue {
                try await OrderService.liveValue
                    .saveOrder(OrderServiceTestSupport.makeOrder(id: "A1"))
            } matching: {
                $0.description.contains("ledgerMirroring")
            }
            try await withKnownIssue {
                try await CampaignService.liveValue
                    .saveCampaign(.fixture(id: "C1", name: "四月團"))
            } matching: {
                $0.description.contains("ledgerMirroring")
            }
            try await withKnownIssue {
                _ = try await LookupService.liveValue
                    .addItem(.category, LookupItemAddition(name: "衣服", flags: .none))
            } matching: {
                $0.description.contains("ledgerMirroring")
            }
        }

        // Then
        let orders = try await OrderService.swiftData(database: database).fetchOrders()
        let campaigns = try await CampaignService.swiftData(database: database).fetchCampaigns()
        let read = await LookupService.swiftData(database: database).fetchCatalog()
        #expect(orders.map(\.id) == ["A1"])
        #expect(campaigns.map(\.id) == ["C1"])
        #expect(read.catalog.categories == ["衣服"])
    }

    // spectra-scenario: shadow-dual-write / Refreshing currency metadata
    /// 驗證刷新幣別清單只寫 SwiftData，不經過寫入協調者
    ///
    /// - Throws: 建立或刪除暫存目錄失敗、或刷新失敗時丟出錯誤
    @Test
    func currencyMetadataService_刷新幣別_只寫SwiftData() async throws {
        try await SharedLedgerTestSupport.withMirroring { mirroring, writes in
            // Given
            let responseBody = Data(
                #"{"result":"success","supported_codes":[["JPY","Yen"],["EUR","Euro"]]}"#.utf8
            )
            let httpClient = MockHTTPClient()
            httpClient.dataResult = .success(
                try CurrencyMetadataServiceTestSupport.makeHTTPResponse(body: responseBody)
            )
            let database = BuyLedgerDatabaseTestSupport.makeInMemoryDatabase()
            let service = withDependencies {
                $0.ledgerMirroring = mirroring
            } operation: {
                CurrencyMetadataServiceTestSupport.makeService(
                    database: database,
                    httpClient: httpClient,
                    apiKey: "network-test-key",
                    now: Date(timeIntervalSince1970: 1_700_000_100)
                )
            }
            // 停在快照時，經過協調者的寫入會留在佇列
            let snapshot = await mirroring.coordinator.takeSnapshot {}

            // When
            let isRefreshed = try await service.refreshIfStale(0)
            let nextSnapshot = await mirroring.coordinator.takeSnapshot {}
            await mirroring.coordinator.resume(settlingThrough: nextSnapshot.baseline)

            // Then
            #expect(isRefreshed)
            #expect(try await service.fetchCodes() == [CurrencyCode(rawValue: "EUR"), .jpy])
            #expect(nextSnapshot.baseline == snapshot.baseline)
            #expect(writes.entries == [])
        }
    }
}
