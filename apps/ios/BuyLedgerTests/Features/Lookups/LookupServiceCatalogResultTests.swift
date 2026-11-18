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
        let expected = LookupCatalog(orderSources: ["蝦皮"], categories: ["Apple", "Banana"])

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

    // spectra-scenario: lookup-management / A write adopts the catalog read in its transaction
    /// 驗證付款方式改名撞到既有名稱時，回傳合併旗標後的完整目錄，並等於寫入後另一次讀取的目錄
    ///
    /// - Throws: 資料庫讀寫失敗或未取得目錄時丟出錯誤
    @Test
    func renameItem_付款方式改名撞名_回傳合併旗標的完整目錄且等於另一次讀取() async throws {
        // Given
        let service = LookupServiceTestSupport.makeService(
            database: BuyLedgerDatabaseTestSupport.makeInMemoryDatabase()
        )
        let oldFlags = PaymentMethodFlags(
            isCardless: false,
            isBankTransfer: true,
            isCashOnDelivery: false
        )
        let existingFlags = PaymentMethodFlags(
            isCardless: true,
            isBankTransfer: false,
            isCashOnDelivery: false
        )
        let mergedFlags = PaymentMethodFlags(
            isCardless: true,
            isBankTransfer: true,
            isCashOnDelivery: false
        )
        _ = try await service.addItem(
            .paymentMethod,
            LookupItemAddition(name: "匯款", flags: oldFlags)
        )
        _ = try await service.addItem(
            .paymentMethod,
            LookupItemAddition(name: "銀行匯款", flags: existingFlags)
        )
        let expected = LookupCatalog(paymentMethods: [
            PaymentMethodInfo(name: "銀行匯款", flags: mergedFlags),
        ])

        // When
        let result = try await service.renameItem(
            .paymentMethod,
            LookupItemRename(oldName: "匯款", newName: "銀行匯款")
        )

        // Then
        let catalog = try #require(result)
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
}
