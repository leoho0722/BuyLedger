//
//  LegacyLookupReaderTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import Foundation
import SwiftData
import Testing

@testable import BuyLedger

/// 讀取 SwiftData 主檔的單元測試，涵蓋五種主檔的內容、排序與單一種類讀取失敗
struct LegacyLookupReaderTests {

    // MARK: - Properties

    /// 只在記憶體內的資料庫的建立方式
    private let databaseSupport = BuyLedgerDatabaseTestSupport()

    /// 驗證五種主檔都讀得到，費用項目與訂單來源的設定和寫入時相同
    ///
    /// - Throws: 儲存失敗時丟出 `PersistenceError.saveFailed(underlying:)`
    @Test
    func fetchCatalog_五種主檔都有資料_讀回全部內容() async throws {
        // Given
        let database = databaseSupport.makeInMemoryDatabase()
        let catalog = LookupCatalog(
            orderSourceInfos: [
                .fixture(
                    name: "蝦皮",
                    fees: [FeeItemValue(feeItemName: "平台手續費", value: Decimal(literal: "0.05"))],
                    acceptedPaymentMethods: [
                        AcceptedPaymentMethod(
                            paymentMethodName: "信用卡",
                            fees: [
                                FeeItemValue(feeItemName: "金流手續費", value: Decimal(literal: "0.02")),
                            ]
                        ),
                    ]
                ),
            ],
            categories: ["服飾"],
            paymentMethods: [
                PaymentMethodInfo(name: "信用卡", isCardless: false, isBankTransfer: false),
                PaymentMethodInfo(name: "無卡", isCardless: true, isBankTransfer: false),
            ],
            reconciliationStatuses: ["待對帳"],
            feeItems: [
                .fixture(
                    name: "平台手續費",
                    calculation: .rate,
                    rateBase: .chargedAmount,
                    rounding: .roundUp
                ),
            ]
        )
        try await LegacyStoreTestWriter(database: database).addCatalog(catalog)

        // When
        let result = await LegacyLookupReader(database: database).fetchCatalog()

        // Then
        #expect(result == LookupCatalogReadResult(catalog: catalog, failedKinds: []))
    }

    /// 驗證五種主檔都依自然語言順序排序，數字按大小比較，與寫入先後無關
    ///
    /// - Throws: 儲存失敗時丟出 `PersistenceError.saveFailed(underlying:)`
    @Test
    func fetchCatalog_名稱含數字_依自然語言順序排序() async throws {
        // Given
        let database = databaseSupport.makeInMemoryDatabase()
        let names = ["Record 10", "Record 2", "Record 1"]
        try await LegacyStoreTestWriter(database: database).addCatalog(
            LookupCatalog(
                orderSourceInfos: names.map { .fixture(name: $0) },
                categories: names,
                paymentMethods: names.map { PaymentMethodInfo(name: $0) },
                reconciliationStatuses: names,
                feeItems: names.map { .fixture(name: $0) }
            )
        )

        // When
        let catalog = await LegacyLookupReader(database: database).fetchCatalog().catalog

        // Then
        let sortedNames = ["Record 1", "Record 2", "Record 10"]
        #expect(catalog.orderSourceInfos.map(\.name) == sortedNames)
        #expect(catalog.categories == sortedNames)
        #expect(catalog.paymentMethods.map(\.name) == sortedNames)
        #expect(catalog.reconciliationStatuses == sortedNames)
        #expect(catalog.feeItems.map(\.name) == sortedNames)
    }

    /// 驗證費用項目有讀不懂的值時只把費用項目標成失敗，其他主檔照樣讀出
    ///
    /// - Throws: 儲存失敗時丟出 `PersistenceError.saveFailed(underlying:)`
    @Test
    func fetchCatalog_費用項目讀不懂_只有費用項目失敗() async throws {
        // Given
        let database = databaseSupport.makeInMemoryDatabase()
        try await database.write { context throws(PersistenceError) in
            context.insert(CategoryRecord(name: "服飾"))
            context.insert(
                FeeItemRecord(
                    name: "平台手續費",
                    calculation: "legacy-calculation",
                    rateBase: "chargedAmount",
                    rounding: "unrounded",
                    defaultValue: 0,
                    appliesToNewOrders: false
                )
            )
        }

        // When
        let result = await LegacyLookupReader(database: database).fetchCatalog()

        // Then
        #expect(result.failedKinds == [.feeItem])
        #expect(result.catalog == LookupCatalog(categories: ["服飾"]))
    }

    /// 驗證只計入使用指定付款方式的訂單，三筆中兩筆是信用卡時回傳 2
    ///
    /// - Throws: 資料庫讀寫失敗時丟出 `PersistenceError`
    @Test
    func countOrders_三筆訂單中兩筆使用信用卡_回傳二筆() async throws {
        // Given
        let database = databaseSupport.makeInMemoryDatabase()
        let orderSupport = OrderTestSupport()
        try await LegacyStoreTestWriter(database: database).putOrders([
            orderSupport.makeOrder(id: "COUNT-A", paymentMethod: "信用卡"),
            orderSupport.makeOrder(id: "COUNT-B", paymentMethod: "信用卡"),
            orderSupport.makeOrder(id: "COUNT-C", paymentMethod: "現金"),
        ])

        // When
        let count = try await LegacyLookupReader(database: database)
            .countOrders(paymentMethod: "信用卡")

        // Then
        #expect(count == 2)
    }
}
