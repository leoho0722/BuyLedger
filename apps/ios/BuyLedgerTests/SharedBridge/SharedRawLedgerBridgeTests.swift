//
//  SharedRawLedgerBridgeTests.swift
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

/// Swift 端以 `OrderLedger`、`CampaignLedger` 與 `LookupLedger` 讀取帳本的單元測試，每個入口至少呼叫一次
struct SharedRawLedgerBridgeTests {

    // spectra-scenario: kmp-shared-module / Calling every accessor on iOS
    /// 驗證訂單讀得回相同的內容
    ///
    /// - Throws: 呼叫共用物件失敗時丟出錯誤
    @Test
    func orderLedger_已有一筆訂單_讀回相同的內容() async throws {
        try await SharedTestLedger().withEnvironment { environment in
            // Given
            let ledger = KotlinReference(environment.object.orderLedger())
            let order = SharedData.RawOrder.fixture(id: "A1")
            let orderInput = KotlinReference(order)
            try await SharedContentTestWriter(environment: environment).write {
                try await $0.object.putOrder(order: orderInput.object, stagedPhotoPaths: [])
            }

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
        try await SharedTestLedger().withEnvironment { environment in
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
        try await SharedTestLedger().withEnvironment { environment in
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

    // spectra-scenario: swift-export-interop / A shared operation fails
    /// 驗證資料庫沒有開啟時以結果回報，不會丟出錯誤或終止
    ///
    /// - Throws: 呼叫共用物件或刪除目錄失敗時丟出錯誤
    @Test
    func orderLedger_資料庫沒有開啟_回傳無法使用() async throws {
        // Given
        let directory = try TemporaryLedgerDirectory()
        let environment = SharedLedgerTestSupport().makeEnvironment(in: directory)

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
