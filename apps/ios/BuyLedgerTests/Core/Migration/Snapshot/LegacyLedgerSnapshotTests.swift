//
//  LegacyLedgerSnapshotTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/23.
//

import Dependencies
import Foundation
import SwiftData
import Testing

@testable import BuyLedger

/// `LegacyLedgerSnapshot` 的單元測試，確認讀出的內容和寫入的相同，而且不整理資料
struct LegacyLedgerSnapshotTests {

    /// 驗證主檔、開團與行事曆提醒的每個欄位都和寫入的相同
    ///
    /// - Throws: 資料庫無法寫入或讀取時拋出錯誤
    @Test
    func initContext_主檔與開團各一筆_欄位和寫入的相同() throws {
        // Given
        let openDate = Date(timeIntervalSince1970: 1_000)
        let closeDate = Date(timeIntervalSince1970: 2_000)
        let settledDate = Date(timeIntervalSince1970: 3_000)
        let reminderTime = Date(timeIntervalSince1970: 4_000)
        let fee = PersistedFeeItemValue(feeItemName: "Tax", value: 1)
        let acceptedPaymentMethod = PersistedAcceptedPaymentMethod(
            paymentMethodName: "Card",
            fees: [PersistedFeeItemValue(feeItemName: "Packing", value: 2)]
        )
        let orderSource = OrderSourceRecord(name: "Shop")
        orderSource.fees = [fee]
        orderSource.acceptedPaymentMethods = [acceptedPaymentMethod]
        let container = try makeContainer(
            inserting: [
                CategoryRecord(name: "Tea"),
                PaymentMethodRecord(name: "Card", isCardless: true, isBankTransfer: false),
                orderSource,
                ReconciliationStatusRecord(name: "Done"),
                FeeItemRecord(
                    name: "Tax",
                    calculation: "fixedAmount",
                    rateBase: "foreignCardPayment",
                    rounding: "roundUp",
                    defaultValue: 15,
                    appliesToNewOrders: true
                ),
                CampaignRecord(
                    campaign: Campaign(
                        id: "c1",
                        name: "Spring",
                        openDate: openDate,
                        closeDate: closeDate,
                        status: .closed,
                        settledDate: settledDate,
                        notes: "early"
                    )
                ),
                CampaignReminderRecord(
                    campaignID: "c1",
                    eventIdentifier: "e1",
                    reminderTimestamp: reminderTime
                ),
            ]
        )

        // When
        let snapshot = try LegacyLedgerSnapshot(context: ModelContext(container))

        // Then
        let expected = LegacyLedgerSnapshot(
            categories: ["Tea"],
            paymentMethods: [
                LegacyPaymentMethod(name: "Card", isCardless: true, isBankTransfer: false),
            ],
            orderSources: [
                LegacyOrderSource(
                    name: "Shop",
                    fees: [fee],
                    acceptedPaymentMethods: [acceptedPaymentMethod]
                ),
            ],
            reconciliationStatuses: ["Done"],
            feeItems: [
                LegacyFeeItem(
                    name: "Tax",
                    calculation: "fixedAmount",
                    rateBase: "foreignCardPayment",
                    rounding: "roundUp",
                    defaultValue: 15,
                    appliesToNewOrders: true
                ),
            ],
            campaigns: [
                LegacyCampaign(
                    id: "c1",
                    name: "Spring",
                    openDate: openDate,
                    closeDate: closeDate,
                    statusRaw: "closed",
                    settledDate: settledDate,
                    notes: "early"
                ),
            ],
            reminderLinks: [
                LegacyReminderLink(
                    campaignID: "c1",
                    eventIdentifier: "e1",
                    reminderTimestamp: reminderTime
                ),
            ],
            orders: []
        )
        #expect(snapshot == expected)
    }

    /// 驗證訂單的每個欄位都和寫入的相同，而且不讀照片，照片雜湊是空的
    ///
    /// - Throws: 資料庫無法寫入或讀取，或沒有讀出訂單時拋出錯誤
    @Test
    func initContext_含照片的訂單_欄位相同且照片雜湊為空() throws {
        // Given
        let customer = LedgerCustomer(name: "Amy", initials: "AM", tier: .vip)
        let item = LedgerOrderItem(id: UUID(0), name: "Matcha", quantity: 2, unitPrice: 120)
        let date = Date(timeIntervalSince1970: 5_000)
        let order = LedgerOrder(
            id: "A0001",
            customer: customer,
            status: .purchased,
            currency: .jpy,
            date: date,
            items: [item],
            itemCost: 240,
            domesticShipping: 60,
            internationalShipping: 350,
            foreignDomesticShipping: 80,
            chargedAmount: 1_000,
            cardlessDeductionAmount: 100,
            cardlessSupplementAmount: 20,
            orderSource: "Shop",
            categories: ["Tea"],
            paymentMethod: "Card",
            notes: "fragile",
            reconciliationStatus: "Done",
            campaignNames: ["Spring"],
            paymentReceiptStatus: .received,
            photos: [Data([0x01, 0x02])],
            mergedSourceIDs: ["M1"],
            feeEntries: [
                OrderFeeEntry(
                    name: "Tax",
                    calculation: .rate,
                    rateBase: .chargedAmount,
                    rounding: .unrounded,
                    value: 3,
                    origin: .other
                ),
            ]
        )
        let container = try makeContainer(inserting: [OrderRecord(order: order)])

        // When
        let snapshot = try LegacyLedgerSnapshot(context: ModelContext(container))

        // Then
        var actual = try #require(snapshot.orders.first)
        // 資料庫沒有保存商品項目的識別碼，換成固定值再比較
        actual.items = actual.items.map {
            LedgerOrderItem(
                id: UUID(0),
                name: $0.name,
                quantity: $0.quantity,
                unitPrice: $0.unitPrice
            )
        }
        let expected = LegacyOrder(
            id: "A0001",
            customer: customer,
            status: .purchased,
            currency: "JPY",
            date: date,
            items: [item],
            itemCost: 240,
            domesticShipping: 60,
            internationalShipping: 350,
            foreignDomesticShipping: 80,
            chargedAmount: 1_000,
            cardlessDeductionAmount: 100,
            cardlessSupplementAmount: 20,
            orderSource: "Shop",
            categories: ["Tea"],
            paymentMethod: "Card",
            notes: "fragile",
            reconciliationStatus: "Done",
            campaignNames: ["Spring"],
            paymentReceiptStatus: "received",
            photoHashes: [],
            mergedSourceIDs: ["M1"],
            feeEntries: [
                PersistedFeeEntry(
                    name: "Tax",
                    calculation: "rate",
                    rateBase: "chargedAmount",
                    rounding: "unrounded",
                    value: 3,
                    origin: "other"
                ),
            ]
        )
        #expect(actual == expected)
    }

    /// 驗證同編號的兩筆訂單都讀出，不合併
    ///
    /// - Throws: 資料庫無法寫入或讀取時拋出錯誤
    @Test
    func initContext_同編號的兩筆訂單_讀出兩筆() throws {
        // Given
        let orders = ["first", "second"].map {
            LedgerOrder.fixture(id: "A0001", notes: $0)
        }
        let container = try makeContainer(inserting: orders.map { OrderRecord(order: $0) })

        // When
        let snapshot = try LegacyLedgerSnapshot(context: ModelContext(container))

        // Then
        #expect(snapshot.orders.map(\.id) == ["A0001", "A0001"])
        #expect(snapshot.orders.map(\.notes).sorted() == ["first", "second"])
    }

    /// 驗證同名的兩個類別都讀出，不合併
    ///
    /// - Throws: 資料庫無法寫入或讀取時拋出錯誤
    @Test
    func initContext_同名的兩個類別_讀出兩筆() throws {
        // Given
        let container = try makeContainer(
            inserting: [CategoryRecord(name: "Tea"), CategoryRecord(name: "Tea")]
        )

        // When
        let snapshot = try LegacyLedgerSnapshot(context: ModelContext(container))

        // Then
        #expect(snapshot.categories == ["Tea", "Tea"])
    }

    /// 驗證沒有對應列舉值的開團狀態原樣讀出，不丟錯
    ///
    /// - Throws: 資料庫無法寫入或讀取時拋出錯誤
    @Test
    func initContext_不認得的開團狀態_原樣讀出() throws {
        // Given
        let campaign = CampaignRecord(
            campaign: Campaign(
                id: "c1",
                name: "Spring",
                openDate: Date(timeIntervalSince1970: 1_000),
                closeDate: nil,
                status: .ongoing,
                settledDate: nil,
                notes: ""
            )
        )
        campaign.statusRaw = "archived"
        let container = try makeContainer(inserting: [campaign])

        // When
        let snapshot = try LegacyLedgerSnapshot(context: ModelContext(container))

        // Then
        #expect(snapshot.campaigns.map(\.statusRaw) == ["archived"])
    }
}

// MARK: - Private Method

private extension LegacyLedgerSnapshotTests {

    /// 建立記憶體資料庫並寫入紀錄
    ///
    /// - Parameter records: 要寫入的紀錄
    /// - Returns: 已儲存全部紀錄的資料庫
    /// - Throws: 儲存失敗時拋出錯誤
    func makeContainer(inserting records: [any PersistentModel]) throws -> ModelContainer {
        let container = TestContainerCreationLock.withLock {
            PersistenceContainer.makeInMemory(for: .testing)
        }
        let context = ModelContext(container)
        for record in records {
            context.insert(record)
        }
        try context.save()
        return container
    }
}
