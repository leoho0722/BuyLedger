//
//  LookupServiceCatalogResultTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/11/17.
//

import Foundation
import Testing

@testable import BuyLedger

/// `LookupService` 的單元測試，涵蓋寫入回傳的完整目錄，以及交易結尾讀取目錄失敗時整筆寫入失敗
struct LookupServiceCatalogResultTests {

    // spectra-scenario: lookup-management / A write adopts the catalog read in its transaction
    /// 驗證新增商品類別後，回傳含既有項目與新項目的完整目錄，並等於寫入後另一次讀取的目錄
    ///
    /// - Throws: 資料庫讀寫失敗時丟出 `PersistenceError`
    @Test
    func addItem_新增類別_回傳完整目錄且等於另一次讀取() async throws {
        // Given
        let service = LookupServiceTestSupport.makeService(
            database: BuyLedgerDatabaseTestSupport.makeInMemoryDatabase()
        )
        _ = try await service.addItem(.orderSource, LookupItemAddition(name: "蝦皮", flags: .none))
        _ = try await service.addItem(.category, LookupItemAddition(name: "Apple", flags: .none))
        let expected = LookupCatalog(
            orderSourceInfos: [.fixture(name: "蝦皮")],
            categories: ["Apple", "Banana"]
        )

        // When
        let catalog = try await service.addItem(
            .category,
            LookupItemAddition(name: "Banana", flags: .none)
        )

        // Then
        let readBack = await service.fetchCatalog().catalog
        #expect(catalog == expected)
        #expect(catalog == readBack)
    }

    // spectra-scenario: lookup-management / A write adopts the catalog read in its transaction
    /// 驗證刪除商品類別後，回傳不含該項目的完整目錄，並等於寫入後另一次讀取的目錄
    ///
    /// - Throws: 資料庫讀寫失敗時丟出 `PersistenceError`
    @Test
    func removeItem_刪除類別_回傳完整目錄且等於另一次讀取() async throws {
        // Given
        let service = LookupServiceTestSupport.makeService(
            database: BuyLedgerDatabaseTestSupport.makeInMemoryDatabase()
        )
        _ = try await service.addItem(.category, LookupItemAddition(name: "Apple", flags: .none))
        _ = try await service.addItem(.category, LookupItemAddition(name: "Banana", flags: .none))
        let expected = LookupCatalog(categories: ["Banana"])

        // When
        let catalog = try await service.removeItem(.category, "Apple")

        // Then
        let readBack = await service.fetchCatalog().catalog
        #expect(catalog == expected)
        #expect(catalog == readBack)
    }

    /// 驗證新名稱與原名稱相同而沒有寫入時，`renameItem` 回傳 `nil` 表示不採用
    ///
    /// - Throws: 資料庫寫入失敗時丟出 `PersistenceError`
    @Test
    func renameItem_新名稱與原名稱相同_回傳nil() async throws {
        // Given
        let service = LookupServiceTestSupport.makeService(
            database: BuyLedgerDatabaseTestSupport.makeInMemoryDatabase()
        )
        _ = try await service.addItem(.category, LookupItemAddition(name: "Apple", flags: .none))

        // When
        let result = try await service.renameItem(
            .category,
            LookupItemRename(oldName: "Apple", newName: "Apple")
        )

        // Then
        #expect(result == nil)
    }

    // spectra-scenario: lookup-management / A write adopts the catalog read in its transaction
    /// 驗證付款方式編輯改名並改旗標後，回傳重算的訂單與完整目錄，目錄等於寫入後另一次讀取的目錄
    ///
    /// - Throws: 資料庫讀寫失敗或未取得結果時丟出錯誤
    @Test
    func applyPaymentMethodEdit_改名並改旗標_回傳訂單與完整目錄且目錄等於另一次讀取() async throws {
        // Given
        let database = BuyLedgerDatabaseTestSupport.makeInMemoryDatabase()
        let service = LookupServiceTestSupport.makeService(database: database)
        let order = LookupServiceTestSupport.makePaymentOrder(id: "PM-CATALOG", paymentMethod: "匯款")
        _ = try await service.addItem(.paymentMethod, LookupItemAddition(name: "匯款", flags: .none))
        try await OrderServiceTestSupport.seed([order], database: database)
        let editedFlags = PaymentMethodFlags(
            isCardless: false,
            isBankTransfer: true,
            isCashOnDelivery: false
        )
        let expected = LookupCatalog(paymentMethods: [
            PaymentMethodInfo(name: "銀行匯款", flags: editedFlags),
        ])

        // When
        let result = try await service.applyPaymentMethodEdit("匯款", "銀行匯款", editedFlags)

        // Then
        let edit = try #require(result)
        let readBack = await service.fetchCatalog().catalog
        #expect(edit.catalog == expected)
        #expect(edit.catalog == readBack)
        #expect(edit.affectedOrders.map(\.id) == ["PM-CATALOG"])
    }

    // spectra-scenario: lookup-management / A failing catalog read fails the write
    /// 驗證交易結尾讀取目錄失敗時 (以交易主體之後注入的查詢錯誤代表)，`addItem` 丟出查詢失敗，主檔維持原值
    ///
    /// - Throws: 資料庫讀寫失敗，或未取得錯誤、錯誤不是 `.fetchFailed(underlying:)` 時丟出錯誤
    @Test
    func addItem_交易結尾讀取目錄失敗_丟出查詢失敗且主檔不變() async throws {
        // Given
        let database = BuyLedgerDatabaseTestSupport.makeInMemoryDatabase()
        let mock = MockBuyLedgerDatabase(database: database)
        let service = LookupServiceTestSupport.makeService(database: mock)
        _ = try await service.addItem(.category, LookupItemAddition(name: "Apple", flags: .none))
        mock.mode = .writeFailureAfterBody(
            error: PersistenceError.fetchFailed(
                underlying: TestDependencies.makeUnderlyingError(
                    message: "lookup catalog read failed"
                )
            )
        )
        var actualError: PersistenceError?

        // When
        do {
            _ = try await service.addItem(
                .category,
                LookupItemAddition(name: "Banana", flags: .none)
            )
        } catch {
            actualError = error
        }

        // Then
        let error = try #require(actualError)
        let actualFetchFailure: (any Error)?
        switch error {
        case .fetchFailed(let underlying):
            actualFetchFailure = underlying

        case .saveFailed, .containerCreationFailed:
            actualFetchFailure = nil
        }
        let fetchFailure = try #require(actualFetchFailure)
        #expect(fetchFailure.localizedDescription == "lookup catalog read failed")
        let storedService = LookupServiceTestSupport.makeService(database: database)
        let categories = await storedService.fetchCatalog().catalog.categories
        #expect(categories == ["Apple"])
    }

    // spectra-scenario: app-layer-boundaries / The lookup kinds share one service
    /// 驗證五種主檔都有資料時，單次讀取回傳含費用項目與訂單來源設定的完整目錄，且沒有讀取失敗的種類
    ///
    /// - Throws: 資料庫讀寫失敗時丟出 `PersistenceError`
    @Test
    func fetchCatalog_五種主檔都有資料_讀回費用項目與訂單來源設定() async throws {
        // Given
        let service = LookupServiceTestSupport.makeService(
            database: BuyLedgerDatabaseTestSupport.makeInMemoryDatabase()
        )
        try await seedFiveKinds(into: service)

        // When
        let result = await service.fetchCatalog()

        // Then
        #expect(result.catalog == expectedFiveKindCatalog())
        #expect(result.failedKinds.isEmpty)
    }

    // spectra-scenario: lookup-management / A write adopts the catalog read in its transaction
    /// 驗證已有費用項目與訂單來源設定時，新增商品類別回傳的完整目錄仍含五種資料，並等於寫入後另一次讀取
    ///
    /// - Throws: 資料庫讀寫失敗時丟出 `PersistenceError`
    @Test
    func addItem_已有費用項目與訂單來源設定_回傳含五種資料的完整目錄且等於另一次讀取() async throws {
        // Given
        let service = LookupServiceTestSupport.makeService(
            database: BuyLedgerDatabaseTestSupport.makeInMemoryDatabase()
        )
        try await seedFiveKinds(into: service)

        // When
        let catalog = try await service.addItem(
            .category,
            LookupItemAddition(name: "Banana", flags: .none)
        )

        // Then
        let readBack = await service.fetchCatalog().catalog
        #expect(catalog.feeItems == expectedFiveKindCatalog().feeItems)
        #expect(catalog.orderSourceInfos == expectedFiveKindCatalog().orderSourceInfos)
        #expect(catalog.categories == ["Apple", "Banana"])
        #expect(catalog == readBack)
    }
}

// MARK: - Private Method

private extension LookupServiceCatalogResultTests {

    /// 以服務寫入五種主檔：蝦皮設定平台手續費 5%、類別 Apple、信用卡、待對帳與平台手續費
    ///
    /// - Parameter service: 要寫入的主檔 Service
    /// - Throws: 資料庫寫入失敗時丟出 `PersistenceError`
    func seedFiveKinds(into service: LookupService) async throws {
        _ = try await service.addItem(.orderSource, LookupItemAddition(name: "蝦皮", flags: .none))
        _ = try await service.addItem(.category, LookupItemAddition(name: "Apple", flags: .none))
        _ = try await service.addItem(.paymentMethod, LookupItemAddition(name: "信用卡", flags: .none))
        _ = try await service.addItem(
            .reconciliationStatus,
            LookupItemAddition(name: "待對帳", flags: .none)
        )
        _ = try await service.addFeeItem(
            FeeItemInfo.fixture(
                name: "平台手續費",
                calculation: .rate,
                rateBase: .chargedAmount,
                rounding: .roundUp
            )
        )
        _ = try await service.updateOrderSource(
            "蝦皮",
            OrderSourceInfo.fixture(
                name: "蝦皮",
                fees: [
                    FeeItemValue(feeItemName: "平台手續費", value: Decimal.literal("0.05")),
                ]
            ),
            .refuse
        )
    }

    /// 建立五種主檔寫入後預期的完整目錄
    ///
    /// - Returns: 含蝦皮設定、類別、付款方式、對帳狀態與費用項目的目錄
    func expectedFiveKindCatalog() -> LookupCatalog {
        LookupCatalog(
            orderSourceInfos: [
                OrderSourceInfo(
                    name: "蝦皮",
                    fees: [
                        FeeItemValue(feeItemName: "平台手續費", value: Decimal.literal("0.05")),
                    ],
                    acceptedPaymentMethods: []
                ),
            ],
            categories: ["Apple"],
            paymentMethods: [PaymentMethodInfo(name: "信用卡", flags: .none)],
            reconciliationStatuses: ["待對帳"],
            feeItems: [
                FeeItemInfo(
                    name: "平台手續費",
                    calculation: .rate,
                    rateBase: .chargedAmount,
                    rounding: .roundUp,
                    defaultValue: 0,
                    appliesToNewOrders: false
                ),
            ]
        )
    }
}
