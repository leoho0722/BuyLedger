//
//  SharedLedgerBridgeTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/24.
//

import BuyLedgerShared
import BuyLedgerSharedData
import BuyLedgerSharedDebugSupport
import Foundation
import Testing

@testable import BuyLedger

/// Swift 端讀取共用帳本的單元測試，每個入口至少呼叫一次
struct SharedLedgerBridgeTests {

    // spectra-scenario: kmp-shared-module / Calling every accessor on iOS
    /// 驗證測試的讀取物件讀得回寫入的每一種內容
    ///
    /// - Throws: 呼叫共用物件失敗時丟出錯誤
    @Test("測試的讀取物件讀得回寫入的每一種內容")
    func makeLedgerContentReader_寫入每一種內容_讀回相同的內容() async throws {
        try await SharedTestLedger().withEnvironment { environment in
            // Given
            let orders = SharedOrderTestAccess(environment: environment, makeUUID: { UUID() })
            let campaigns = SharedCampaignTestAccess(environment: environment)
            let lookups = SharedLookupTestAccess(environment: environment)
            let feeItem = FeeItemInfo.fixture(name: "手續費")
            let paymentMethod = PaymentMethodInfo(name: "轉帳", isCardless: false, isBankTransfer: true)
            let source = OrderSourceInfo.fixture(name: "官網")
            let campaign = Campaign.fixture(id: "C1")
            let link = CampaignReminderLink(
                eventIdentifier: "event-1",
                reminderTimestamp: Date(timeIntervalSince1970: 5)
            )
            let order = LedgerOrder.fixture(id: "A1")

            // When
            try await lookups.putCategory("精品")
            try await lookups.putReconciliationStatus("待對帳")
            try await lookups.putPaymentMethod(paymentMethod)
            try await lookups.putFeeItem(feeItem)
            try await lookups.putOrderSource(source)
            try await campaigns.putCampaign(campaign)
            try await campaigns.putReminderLink(link, forCampaign: "C1")
            try await orders.putOrder(order)
            let catalog = try await lookups.fetchCatalog()

            // Then
            #expect(catalog.categories == ["精品"])
            #expect(catalog.reconciliationStatuses == ["待對帳"])
            #expect(catalog.paymentMethods == [paymentMethod])
            #expect(catalog.feeItems == [feeItem])
            #expect(catalog.orderSourceInfos == [source])
            #expect(try await campaigns.fetchCampaigns() == [campaign])
            #expect(try await campaigns.fetchReminderLinks() == ["C1": link])
            #expect(try await orders.fetchOrders() == [order])
        }
    }

    // spectra-scenario: swift-export-interop / A shared operation fails
    /// 驗證資料庫沒有開啟時測試的讀取物件以結果回報失敗，不會終止或當成沒有資料
    ///
    /// - Throws: 呼叫共用物件或刪除目錄失敗時丟出錯誤
    @Test("資料庫沒有開啟時，測試的讀取物件回報失敗")
    func makeLedgerContentReader_資料庫沒有開啟_回報失敗() async throws {
        // Given
        let directory = try TemporaryLedgerDirectory()
        let environment = SharedLedgerTestSupport().makeEnvironment(in: directory)

        // When
        let result = try await makeLedgerContentReader(environment: environment).read()

        // Then
        guard case .failed(let failed) = result.sealedType() else {
            Issue.record("沒有開啟資料庫卻讀取成功")
            return
        }
        #expect(!failed.value.reason.isEmpty)
        try await environment.close()
        try directory.remove()
    }

    /// 驗證幣別清單的快取可以由 Swift 取代並讀回
    ///
    /// - Throws: 呼叫共用物件失敗時丟出錯誤
    @Test
    func currencyCache_取代快取_讀回代碼與更新時間() async throws {
        try await SharedTestLedger().withEnvironment { environment in
            // Given
            let cache = KotlinReference(environment.object.currencyCache())

            // When
            let written = try await cache.object.replaceAll(
                codes: ["USD", "JPY"],
                updatedAtEpochMillis: 1_001
            )
            let read = try await cache.object.fetch()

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
}
