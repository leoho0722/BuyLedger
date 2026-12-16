//
//  LookupServiceFeeItemCascadeTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/11/18.
//

import Foundation
import Testing

@testable import BuyLedger

/// `LookupService` 的單元測試，涵蓋費用項目改名、合併與刪除時連動訂單來源設定與訂單的費用清單
struct LookupServiceFeeItemCascadeTests {

    // MARK: - Properties

    /// 收款 1770 時的三種費用快照與預期合成結果
    private static let combinedEntryExamples: [CombinedEntryExample] = [
        CombinedEntryExample(
            renamedEntry: rateEntry("金流費", "0.005"),
            existingEntry: rateEntry("金流手續費", "0.02"),
            expectedEntry: rateEntry("金流手續費", "0.025")
        ),
        CombinedEntryExample(
            renamedEntry: fixedEntry("金流費", 10),
            existingEntry: rateEntry("金流手續費", "0.02"),
            expectedEntry: fixedEntry("金流手續費", Decimal.literal("45.4"))
        ),
        CombinedEntryExample(
            renamedEntry: rateEntry("金流費", "0.005", rounding: .roundDown),
            existingEntry: rateEntry("金流手續費", "0.02", rounding: .roundDown),
            expectedEntry: fixedEntry("金流手續費", 43)
        ),
    ]

    /// 刷卡手續費快照：不受費用項目改名影響的訂單費用
    private let cardEntry = OrderFeeEntry(
        name: "刷卡手續費",
        calculation: .rate,
        rateBase: .foreignCardPayment,
        rounding: .unrounded,
        value: Decimal.literal("0.015"),
        origin: .other
    )

    // spectra-scenario: order-fee-items / Renaming a fee item updates orders and sources
    /// 驗證金流手續費改名為金流費後，有該費用的訂單改用新名稱且數值不變，訂單來源組合的引用也改用新名稱
    ///
    /// - Throws: 資料庫讀寫失敗時丟出 `PersistenceError`；讀不到改寫後的訂單時由 `#require` 丟出
    @Test
    func updateFeeItem_改名成不存在的名稱_訂單費用與訂單來源設定都改用新名稱() async throws {
        // Given
        let database = BuyLedgerDatabaseTestSupport.makeInMemoryDatabase()
        let service = LookupServiceTestSupport.makeService(database: database)
        try await seed(
            service: service,
            feeItems: [rateItem("金流手續費")],
            orderSources: [shopeeAccepting(feeName: "金流手續費", value: "0.02")]
        )
        let orderA = LedgerOrder.fixture(
            id: "A",
            chargedAmount: 1770,
            feeEntries: [cardEntry, Self.rateEntry("金流手續費", "0.02")]
        )
        let orderB = LedgerOrder.fixture(id: "B", chargedAmount: 1770, feeEntries: [cardEntry])
        try await OrderServiceTestSupport.seed([orderA, orderB], database: database)

        // When
        let outcome = try await service.updateFeeItem("金流手續費", rateItem("金流費"), .refuse)

        // Then
        let result = try #require(writtenResult(outcome))
        let expectedA = LedgerOrder.fixture(
            id: "A",
            chargedAmount: 1770,
            feeEntries: [cardEntry, Self.rateEntry("金流費", "0.02")]
        )
        let storedA = try await OrderServiceTestSupport.fetchOrder(id: "A", from: database)
        let storedB = try await OrderServiceTestSupport.fetchOrder(id: "B", from: database)
        #expect(result.catalog.feeItems == [rateItem("金流費")])
        #expect(
            result.catalog.orderSourceInfos == [
                shopeeAccepting(feeName: "金流費", value: "0.02"),
            ]
        )
        #expect(result.affectedOrders == [expectedA])
        #expect(storedA == expectedA)
        #expect(storedB == orderB)
    }

    // spectra-scenario: order-fee-items / A failed rename changes nothing
    /// 驗證儲存失敗時 (交易主體之後保存被拒)，費用項目、訂單來源設定與訂單都維持原本的名稱
    ///
    /// - Throws: 暫存資料庫建立或資料讀寫失敗時丟出錯誤；未取得錯誤時由 `#require` 丟出
    @Test
    func updateFeeItem_改名後儲存失敗_費用項目設定與訂單都維持原名稱() async throws {
        // Given
        let fixture = try ResidueProbeModels.makeDiskFixture()
        defer {
            BuyLedgerDatabaseTestSupport.removeTemporaryDirectory(at: fixture.directoryURL)
        }
        let database = BuyLedgerDatabaseTestSupport.makeDatabase(with: fixture)
        let seedService = LookupServiceTestSupport.makeService(database: database)
        try await seed(
            service: seedService,
            feeItems: [rateItem("金流手續費")],
            orderSources: [shopeeAccepting(feeName: "金流手續費", value: "0.02")]
        )
        let order = LedgerOrder.fixture(
            id: "A",
            chargedAmount: 1770,
            feeEntries: [Self.rateEntry("金流手續費", "0.02")]
        )
        try await OrderServiceTestSupport.seed([order], database: database)
        let mockDatabase = MockBuyLedgerDatabase(database: database)
        mockDatabase.mode = .saveFailureAfterBody
        let failingService = LookupServiceTestSupport.makeService(database: mockDatabase)
        var actualError: PersistenceError?

        // When
        do {
            _ = try await failingService.updateFeeItem("金流手續費", rateItem("金流費"), .refuse)
        } catch {
            actualError = error
        }

        // Then
        let error = try #require(actualError)
        let isSaveFailure: Bool
        switch error {
        case .saveFailed:
            isSaveFailure = true

        case .fetchFailed, .containerCreationFailed:
            isSaveFailure = false
        }
        #expect(isSaveFailure)
        let readBack = await seedService.fetchCatalog().catalog
        let storedOrder = try await OrderServiceTestSupport.fetchOrder(id: "A", from: database)
        #expect(readBack.feeItems == [rateItem("金流手續費")])
        #expect(
            readBack.orderSourceInfos == [
                shopeeAccepting(feeName: "金流手續費", value: "0.02"),
            ]
        )
        #expect(storedOrder == order)
    }

    // spectra-scenario: order-fee-items / A rename that is not a merge still combines same-name entries
    /// 驗證包材費已刪除但訂單 A 仍留著固定 30 的包材費時，把運費補貼 (固定 20) 改名為包材費，訂單 A 合成一筆固定 50
    ///
    /// - Throws: 資料庫讀寫失敗時丟出 `PersistenceError`；讀不到改寫後的訂單時由 `#require` 丟出
    @Test
    func updateFeeItem_改名成已刪除的名稱_訂單上的同名費用合成一筆() async throws {
        // Given
        let database = BuyLedgerDatabaseTestSupport.makeInMemoryDatabase()
        let service = LookupServiceTestSupport.makeService(database: database)
        try await seed(service: service, feeItems: [fixedItem("運費補貼", 20)], orderSources: [])
        let keptEntry = OrderFeeEntry(
            name: "包材費",
            calculation: .fixedAmount,
            rateBase: .foreignCardPayment,
            rounding: .unrounded,
            value: 30,
            origin: .other
        )
        let orderA = LedgerOrder.fixture(
            id: "A",
            chargedAmount: 1770,
            feeEntries: [keptEntry, Self.fixedEntry("運費補貼", 20, origin: .other)]
        )
        try await OrderServiceTestSupport.seed([orderA], database: database)

        // When
        let outcome = try await service.updateFeeItem("運費補貼", fixedItem("包材費", 20), .refuse)

        // Then
        let result = try #require(writtenResult(outcome))
        let combined = OrderFeeEntry(
            name: "包材費",
            calculation: .fixedAmount,
            rateBase: .foreignCardPayment,
            rounding: .unrounded,
            value: 50,
            origin: .other
        )
        let storedA = try await OrderServiceTestSupport.fetchOrder(id: "A", from: database)
        #expect(result.catalog.feeItems == [fixedItem("包材費", 20)])
        #expect(
            result.affectedOrders == [
                LedgerOrder.fixture(id: "A", chargedAmount: 1770, feeEntries: [combined]),
            ]
        )
        #expect(storedA?.feeEntries == [combined])
    }

    /// 驗證改名時只回傳費用清單真的改變的訂單，沒有該費用或只有其他費用的訂單不在其中
    ///
    /// - Throws: 資料庫讀寫失敗時丟出 `PersistenceError`；未寫入成功時由 `#require` 丟出
    @Test
    func updateFeeItem_改名_只回傳費用清單有變的訂單() async throws {
        // Given
        let database = BuyLedgerDatabaseTestSupport.makeInMemoryDatabase()
        let service = LookupServiceTestSupport.makeService(database: database)
        try await seed(service: service, feeItems: [rateItem("金流手續費")], orderSources: [])
        let withFee = Self.rateEntry("金流手續費", "0.02")
        try await OrderServiceTestSupport.seed(
            [
                LedgerOrder.fixture(id: "A1", feeEntries: [withFee]),
                LedgerOrder.fixture(id: "A2", feeEntries: [cardEntry, withFee]),
                LedgerOrder.fixture(id: "B", feeEntries: [cardEntry]),
                LedgerOrder.fixture(id: "C"),
            ],
            database: database
        )

        // When
        let outcome = try await service.updateFeeItem("金流手續費", rateItem("金流費"), .refuse)

        // Then
        let result = try #require(writtenResult(outcome))
        #expect(result.affectedOrders.map(\.id).sorted() == ["A1", "A2"])
    }

    // spectra-scenario: order-fee-items / Deleting a fee item keeps it on existing orders
    /// 驗證刪除被訂單來源引用的包材費後，訂單來源設定不再引用它但保留接受的付款方式，既有訂單保留包材費
    ///
    /// - Throws: 資料庫讀寫失敗時丟出 `PersistenceError`
    @Test
    func removeFeeItem_刪除被引用的費用項目_訂單來源設定移除引用且訂單保留費用() async throws {
        // Given
        let database = BuyLedgerDatabaseTestSupport.makeInMemoryDatabase()
        let service = LookupServiceTestSupport.makeService(database: database)
        try await seed(
            service: service,
            feeItems: [fixedItem("包材費", 30), rateItem("金流手續費")],
            orderSources: [
                OrderSourceInfo.fixture(
                    name: "蝦皮",
                    fees: [LookupServiceTestSupport.feeValue("包材費", "30")],
                    acceptedPaymentMethods: [
                        AcceptedPaymentMethod(
                            paymentMethodName: "信用卡",
                            fees: [LookupServiceTestSupport.feeValue("金流手續費", "0.02")]
                        ),
                    ]
                ),
            ]
        )
        let order = LedgerOrder.fixture(
            id: "A",
            chargedAmount: 1770,
            feeEntries: [Self.fixedEntry("包材費", 30, origin: .orderSource)]
        )
        try await OrderServiceTestSupport.seed([order], database: database)

        // When
        let catalog = try await service.removeFeeItem("包材費")

        // Then
        let storedOrder = try await OrderServiceTestSupport.fetchOrder(id: "A", from: database)
        #expect(catalog.feeItems == [rateItem("金流手續費")])
        #expect(
            catalog.orderSourceInfos == [
                OrderSourceInfo.fixture(
                    name: "蝦皮",
                    fees: [],
                    acceptedPaymentMethods: [
                        AcceptedPaymentMethod(
                            paymentMethodName: "信用卡",
                            fees: [LookupServiceTestSupport.feeValue("金流手續費", "0.02")]
                        ),
                    ]
                ),
            ]
        )
        #expect(storedOrder == order)
    }

    /// 驗證改名撞到既有名稱且處理方式為拒絕時，回傳名稱已存在，兩個費用項目、設定與訂單都不變
    ///
    /// - Throws: 資料庫讀寫失敗時丟出 `PersistenceError`
    @Test
    func updateFeeItem_撞名且政策為拒絕_回傳名稱已存在且全部不變() async throws {
        // Given
        let database = BuyLedgerDatabaseTestSupport.makeInMemoryDatabase()
        let service = LookupServiceTestSupport.makeService(database: database)
        try await seed(
            service: service,
            feeItems: [rateItem("金流費"), rateItem("金流手續費")],
            orderSources: []
        )
        let order = LedgerOrder.fixture(
            id: "A",
            chargedAmount: 1770,
            feeEntries: [Self.rateEntry("金流費", "0.005"), Self.rateEntry("金流手續費", "0.02")]
        )
        try await OrderServiceTestSupport.seed([order], database: database)

        // When
        let outcome = try await service.updateFeeItem("金流費", rateItem("金流手續費"), .refuse)

        // Then
        let readBack = await service.fetchCatalog().catalog
        let storedOrder = try await OrderServiceTestSupport.fetchOrder(id: "A", from: database)
        #expect(outcome == .rejected(.nameAlreadyUsed))
        #expect(
            sortedByName(readBack.feeItems)
                == sortedByName([rateItem("金流費"), rateItem("金流手續費")])
        )
        #expect(storedOrder == order)
    }

    // spectra-scenario: lookup-management / Merging fee items keeps the existing name's placement within an order source
    /// 驗證蝦皮自身費用有平台手續費 5%、信用卡費用有平台費 1% 時，平台費改名合併並保留既有設定，信用卡不再有平台費
    ///
    /// - Throws: 資料庫讀寫失敗時丟出 `PersistenceError`；未寫入成功時由 `#require` 丟出
    @Test
    func updateFeeItem_合併並保留既有設定_訂單來源保留既有名稱的位置與數值() async throws {
        // Given
        let database = BuyLedgerDatabaseTestSupport.makeInMemoryDatabase()
        let service = LookupServiceTestSupport.makeService(database: database)
        let existing = rateItem("平台手續費", value: "0.05")
        try await seed(
            service: service,
            feeItems: [existing, rateItem("平台費", value: "0.01")],
            orderSources: [
                OrderSourceInfo.fixture(
                    name: "蝦皮",
                    fees: [LookupServiceTestSupport.feeValue("平台手續費", "0.05")],
                    acceptedPaymentMethods: [
                        AcceptedPaymentMethod(
                            paymentMethodName: "信用卡",
                            fees: [LookupServiceTestSupport.feeValue("平台費", "0.01")]
                        ),
                    ]
                ),
            ]
        )

        // When
        let outcome = try await service.updateFeeItem(
            "平台費",
            rateItem("平台手續費", value: "0.07"),
            .mergeKeepingExisting
        )

        // Then
        let result = try #require(writtenResult(outcome))
        #expect(result.catalog.feeItems == [existing])
        #expect(
            result.catalog.orderSourceInfos == [
                OrderSourceInfo.fixture(
                    name: "蝦皮",
                    fees: [LookupServiceTestSupport.feeValue("平台手續費", "0.05")],
                    acceptedPaymentMethods: [
                        AcceptedPaymentMethod(paymentMethodName: "信用卡", fees: []),
                    ]
                ),
            ]
        )
    }

    /// 驗證同一個組合的費用清單同時有平台費與平台手續費時，合併後只留下既有名稱的那筆與它的數值
    ///
    /// - Throws: 資料庫讀寫失敗時丟出 `PersistenceError`；未寫入成功時由 `#require` 丟出
    @Test
    func updateFeeItem_合併時同一清單並存_保留既有名稱的數值() async throws {
        // Given
        let database = BuyLedgerDatabaseTestSupport.makeInMemoryDatabase()
        let service = LookupServiceTestSupport.makeService(database: database)
        try await seed(
            service: service,
            feeItems: [rateItem("平台手續費"), rateItem("平台費")],
            orderSources: [
                OrderSourceInfo.fixture(
                    name: "蝦皮",
                    acceptedPaymentMethods: [
                        AcceptedPaymentMethod(
                            paymentMethodName: "信用卡",
                            fees: [
                                LookupServiceTestSupport.feeValue("平台費", "0.01"),
                                LookupServiceTestSupport.feeValue("平台手續費", "0.05"),
                            ]
                        ),
                    ]
                ),
            ]
        )

        // When
        let outcome = try await service.updateFeeItem(
            "平台費",
            rateItem("平台手續費"),
            .mergeKeepingExisting
        )

        // Then
        let result = try #require(writtenResult(outcome))
        #expect(
            result.catalog.orderSourceInfos == [
                OrderSourceInfo.fixture(
                    name: "蝦皮",
                    acceptedPaymentMethods: [
                        AcceptedPaymentMethod(
                            paymentMethodName: "信用卡",
                            fees: [LookupServiceTestSupport.feeValue("平台手續費", "0.05")]
                        ),
                    ]
                ),
            ]
        )
    }

    /// 驗證選擇合併並改用新設定時，留下的費用項目採用表單送出的設定，被改名那筆不再存在
    ///
    /// - Throws: 資料庫讀寫失敗時丟出 `PersistenceError`；未寫入成功時由 `#require` 丟出
    @Test
    func updateFeeItem_合併並改用新設定_留下送出的設定() async throws {
        // Given
        let database = BuyLedgerDatabaseTestSupport.makeInMemoryDatabase()
        let service = LookupServiceTestSupport.makeService(database: database)
        try await seed(
            service: service,
            feeItems: [
                FeeItemInfo.fixture(
                    name: "平台手續費",
                    calculation: .rate,
                    rateBase: .chargedAmount,
                    rounding: .roundUp,
                    defaultValue: Decimal.literal("0.05")
                ),
                rateItem("平台費", value: "0.01"),
            ],
            orderSources: []
        )
        let edited = FeeItemInfo.fixture(
            name: "平台手續費",
            calculation: .rate,
            rateBase: .chargedAmount,
            rounding: .unrounded,
            defaultValue: Decimal.literal("0.03"),
            appliesToNewOrders: true
        )

        // When
        let outcome = try await service.updateFeeItem("平台費", edited, .mergeUsingEdited)

        // Then
        let result = try #require(writtenResult(outcome))
        #expect(result.catalog.feeItems == [edited])
    }

    // spectra-scenario: lookup-management / Merging fee items with different calculations is refused while referenced
    /// 驗證平台手續費 (比例) 被蝦皮引用、平台費 (固定金額) 沒被引用時，平台費改名合併被拒絕並列出蝦皮，全部不變
    ///
    /// - Throws: 資料庫讀寫失敗時丟出 `PersistenceError`
    @Test
    func updateFeeItem_合併時兩邊算法不同且被引用_拒絕並列出引用的訂單來源且全部不變() async throws {
        // Given
        let database = BuyLedgerDatabaseTestSupport.makeInMemoryDatabase()
        let service = LookupServiceTestSupport.makeService(database: database)
        let existing = rateItem("平台手續費", value: "0.05")
        let renamed = fixedItem("平台費", 30)
        let shopee = OrderSourceInfo.fixture(
            name: "蝦皮",
            fees: [LookupServiceTestSupport.feeValue("平台手續費", "0.05")]
        )
        try await seed(service: service, feeItems: [existing, renamed], orderSources: [shopee])
        let order = LedgerOrder.fixture(
            id: "A",
            chargedAmount: 1770,
            feeEntries: [Self.fixedEntry("平台費", 30, origin: .orderSource)]
        )
        try await OrderServiceTestSupport.seed([order], database: database)

        // When
        let outcome = try await service.updateFeeItem(
            "平台費",
            fixedItem("平台手續費", 30),
            .mergeKeepingExisting
        )

        // Then
        let readBack = await service.fetchCatalog().catalog
        let storedOrder = try await OrderServiceTestSupport.fetchOrder(id: "A", from: database)
        #expect(outcome == .rejected(.calculationLocked(referencingOrderSources: ["蝦皮"])))
        #expect(sortedByName(readBack.feeItems) == sortedByName([existing, renamed]))
        #expect(readBack.orderSourceInfos == [shopee])
        #expect(storedOrder == order)
    }

    // spectra-scenario: lookup-management / A merge that would change a referenced calculation through the editor is refused
    /// 驗證平台手續費 (比例) 被蝦皮引用、平台費 (比例) 沒被引用時，平台費改名並在同一次編輯改成固定金額，合併被拒絕
    ///
    /// - Throws: 資料庫讀寫失敗時丟出 `PersistenceError`
    @Test
    func updateFeeItem_合併時送出的算法與被引用的既有項目不同_拒絕並列出引用的訂單來源() async throws {
        // Given
        let database = BuyLedgerDatabaseTestSupport.makeInMemoryDatabase()
        let service = LookupServiceTestSupport.makeService(database: database)
        let existing = rateItem("平台手續費", value: "0.05")
        let renamed = rateItem("平台費", value: "0.01")
        let shopee = OrderSourceInfo.fixture(
            name: "蝦皮",
            fees: [LookupServiceTestSupport.feeValue("平台手續費", "0.05")]
        )
        try await seed(service: service, feeItems: [existing, renamed], orderSources: [shopee])

        // When
        let outcome = try await service.updateFeeItem(
            "平台費",
            fixedItem("平台手續費", 30),
            .mergeKeepingExisting
        )

        // Then
        let readBack = await service.fetchCatalog().catalog
        #expect(outcome == .rejected(.calculationLocked(referencingOrderSources: ["蝦皮"])))
        #expect(sortedByName(readBack.feeItems) == sortedByName([existing, renamed]))
        #expect(readBack.orderSourceInfos == [shopee])
    }

    /// 驗證既有名稱那筆被引用、被改名那筆沒被引用時，送出時改了算法並選擇改用新設定的合併同樣被拒絕
    ///
    /// - Throws: 資料庫讀寫失敗時丟出 `PersistenceError`
    @Test
    func updateFeeItem_既有名稱被引用且送出改算法並改用新設定_拒絕並列出引用的訂單來源() async throws {
        // Given
        let database = BuyLedgerDatabaseTestSupport.makeInMemoryDatabase()
        let service = LookupServiceTestSupport.makeService(database: database)
        let existing = rateItem("平台手續費", value: "0.05")
        let renamed = rateItem("平台費", value: "0.01")
        let shopee = OrderSourceInfo.fixture(
            name: "蝦皮",
            fees: [LookupServiceTestSupport.feeValue("平台手續費", "0.05")]
        )
        try await seed(service: service, feeItems: [existing, renamed], orderSources: [shopee])

        // When
        let outcome = try await service.updateFeeItem(
            "平台費",
            fixedItem("平台手續費", 30),
            .mergeUsingEdited
        )

        // Then
        let readBack = await service.fetchCatalog().catalog
        #expect(outcome == .rejected(.calculationLocked(referencingOrderSources: ["蝦皮"])))
        #expect(sortedByName(readBack.feeItems) == sortedByName([existing, renamed]))
        #expect(readBack.orderSourceInfos == [shopee])
    }

    // spectra-scenario: lookup-management / A merge that would change a referenced calculation through the editor is refused
    /// 驗證原項目已不存在時，仍拒絕以不同算法合併進被引用的既有項目，且不改寫資料
    ///
    /// - Parameter policy: 保留既有設定或採用送出設定的合併政策
    /// - Throws: 資料庫讀寫失敗時丟出錯誤
    @Test(arguments: [FeeItemCollisionPolicy.mergeKeepingExisting, .mergeUsingEdited])
    func updateFeeItem_原項目已不存在且既有算法被引用_拒絕合併且資料不變(policy: FeeItemCollisionPolicy) async throws {
        // Given
        let database = BuyLedgerDatabaseTestSupport.makeInMemoryDatabase()
        let service = LookupServiceTestSupport.makeService(database: database)
        let existing = rateItem("平台手續費", value: "0.05")
        let shopee = OrderSourceInfo.fixture(
            name: "蝦皮",
            fees: [LookupServiceTestSupport.feeValue("平台手續費", "0.05")]
        )
        try await seed(service: service, feeItems: [existing], orderSources: [shopee])
        let order = LedgerOrder.fixture(
            id: "MISSING-ORIGINAL",
            feeEntries: [Self.fixedEntry("平台費", 30)]
        )
        try await OrderServiceTestSupport.seed([order], database: database)

        // When
        let outcome = try await service.updateFeeItem("平台費", fixedItem("平台手續費", 30), policy)

        // Then
        let catalog = await service.fetchCatalog().catalog
        let stored = try await OrderServiceTestSupport.fetchOrder(
            id: "MISSING-ORIGINAL",
            from: database
        )
        #expect(outcome == .rejected(.calculationLocked(referencingOrderSources: ["蝦皮"])))
        #expect(catalog.feeItems == [existing])
        #expect(catalog.orderSourceInfos == [shopee])
        #expect(stored == order)
    }

    /// 驗證被改名那筆被引用、既有名稱那筆沒被引用時，送出時把算法改成與既有名稱那筆相同並保留既有設定，仍被拒絕
    ///
    /// - Throws: 資料庫讀寫失敗時丟出 `PersistenceError`
    @Test
    func updateFeeItem_被改名那筆被引用且送出的算法改成與既有相同_拒絕並列出引用的訂單來源() async throws {
        // Given
        let database = BuyLedgerDatabaseTestSupport.makeInMemoryDatabase()
        let service = LookupServiceTestSupport.makeService(database: database)
        let existing = fixedItem("平台手續費", 30)
        let renamed = rateItem("平台費", value: "0.05")
        let shopee = OrderSourceInfo.fixture(
            name: "蝦皮",
            fees: [LookupServiceTestSupport.feeValue("平台費", "0.05")]
        )
        try await seed(service: service, feeItems: [existing, renamed], orderSources: [shopee])

        // When
        let outcome = try await service.updateFeeItem(
            "平台費",
            fixedItem("平台手續費", 30),
            .mergeKeepingExisting
        )

        // Then
        let readBack = await service.fetchCatalog().catalog
        #expect(outcome == .rejected(.calculationLocked(referencingOrderSources: ["蝦皮"])))
        #expect(sortedByName(readBack.feeItems) == sortedByName([existing, renamed]))
        #expect(readBack.orderSourceInfos == [shopee])
    }

    // spectra-scenario: lookup-management / Merging fee items combines same-name entries on an order / combined entries for an order with charged amount 1770
    /// 驗證金流費改名合併進既有的金流手續費並保留既有設定時，收款 1770 的訂單依範例表合成一筆，其他費用不動
    ///
    /// - Parameter example: 訂單上金流費與金流手續費兩筆費用，與預期合成的金流手續費
    /// - Throws: 資料庫讀寫失敗時丟出 `PersistenceError`；未寫入成功時由 `#require` 丟出
    @Test(arguments: LookupServiceFeeItemCascadeTests.combinedEntryExamples)
    func updateFeeItem_合併費用項目_訂單上的同名費用依範例表合成(example: CombinedEntryExample) async throws {
        // Given
        let database = BuyLedgerDatabaseTestSupport.makeInMemoryDatabase()
        let service = LookupServiceTestSupport.makeService(database: database)
        try await seed(
            service: service,
            feeItems: [rateItem("金流費"), rateItem("金流手續費")],
            orderSources: []
        )
        let order = LedgerOrder.fixture(
            id: "A",
            chargedAmount: 1770,
            feeEntries: [cardEntry, example.renamedEntry, example.existingEntry]
        )
        try await OrderServiceTestSupport.seed([order], database: database)

        // When
        let outcome = try await service.updateFeeItem(
            "金流費",
            rateItem("金流手續費"),
            .mergeKeepingExisting
        )

        // Then
        let result = try #require(writtenResult(outcome))
        let expectedOrder = LedgerOrder.fixture(
            id: "A",
            chargedAmount: 1770,
            feeEntries: [cardEntry, example.expectedEntry]
        )
        let storedOrder = try await OrderServiceTestSupport.fetchOrder(id: "A", from: database)
        #expect(result.affectedOrders == [expectedOrder])
        #expect(storedOrder == expectedOrder)
    }
}

// MARK: - Nested Types

extension LookupServiceFeeItemCascadeTests {

    /// 一組改名合併時訂單上的兩筆費用與預期合成的費用
    struct CombinedEntryExample: Sendable {

        /// 被改名那筆費用 (金流費)
        let renamedEntry: OrderFeeEntry

        /// 既有名稱那筆費用 (金流手續費)，合成後留在它的位置
        let existingEntry: OrderFeeEntry

        /// 預期合成的金流手續費
        let expectedEntry: OrderFeeEntry
    }
}

// MARK: - Private Method

private extension LookupServiceFeeItemCascadeTests {

    /// 建立比例、收款基準的訂單費用快照
    ///
    /// - Parameters:
    ///   - name: 費用名稱
    ///   - value: 十進位字串表示的比例
    ///   - rounding: 尾數處理方式
    ///   - origin: 費用來源
    /// - Returns: 比例費用快照
    static func rateEntry(
        _ name: String,
        _ value: String,
        rounding: FeeRounding = .unrounded,
        origin: FeeEntryOrigin = .paymentMethod
    ) -> OrderFeeEntry {
        OrderFeeEntry(
            name: name,
            calculation: .rate,
            rateBase: .chargedAmount,
            rounding: rounding,
            value: Decimal.literal(value),
            origin: origin
        )
    }

    /// 建立固定金額、不處理尾數的訂單費用快照
    ///
    /// - Parameters:
    ///   - name: 費用名稱
    ///   - value: 固定金額
    ///   - origin: 費用來源
    /// - Returns: 固定金額費用快照
    static func fixedEntry(
        _ name: String,
        _ value: Decimal,
        origin: FeeEntryOrigin = .paymentMethod
    ) -> OrderFeeEntry {
        OrderFeeEntry(
            name: name,
            calculation: .fixedAmount,
            rateBase: .chargedAmount,
            rounding: .unrounded,
            value: value,
            origin: origin
        )
    }

    /// 以服務寫入費用項目與訂單來源設定，付款方式 (信用卡) 與訂單來源記錄一併建立
    ///
    /// - Parameters:
    ///   - service: 要寫入的主檔 Service
    ///   - feeItems: 要新增的費用項目
    ///   - orderSources: 要設定的訂單來源與整份設定
    /// - Throws: 資料庫寫入失敗時丟出 `PersistenceError`
    func seed(
        service: LookupService,
        feeItems: [FeeItemInfo],
        orderSources: [OrderSourceInfo]
    ) async throws {
        for feeItem in feeItems {
            _ = try await service.addFeeItem(feeItem)
        }
        _ = try await service.addItem(.paymentMethod, LookupItemAddition(name: "信用卡", flags: .none))
        for orderSource in orderSources {
            _ = try await service.addItem(
                .orderSource,
                LookupItemAddition(name: orderSource.name, flags: .none)
            )
            _ = try await service.updateOrderSource(orderSource.name, orderSource, .refuse)
        }
    }

    /// 建立收款比例、不處理尾數的費用項目
    ///
    /// - Parameters:
    ///   - name: 費用項目名稱
    ///   - value: 十進位字串表示的預設比例
    /// - Returns: 收款基準的比例費用項目
    func rateItem(_ name: String, value: String = "0.02") -> FeeItemInfo {
        FeeItemInfo.fixture(
            name: name,
            calculation: .rate,
            rateBase: .chargedAmount,
            rounding: .unrounded,
            defaultValue: Decimal.literal(value)
        )
    }

    /// 建立接受信用卡並在該組合設定指定費用的蝦皮資料
    ///
    /// - Parameters:
    ///   - feeName: 組合上的費用項目名稱
    ///   - value: 十進位字串表示的數值
    /// - Returns: 蝦皮的訂單來源設定
    func shopeeAccepting(feeName: String, value: String) -> OrderSourceInfo {
        OrderSourceInfo.fixture(
            name: "蝦皮",
            acceptedPaymentMethods: [
                AcceptedPaymentMethod(
                    paymentMethodName: "信用卡",
                    fees: [LookupServiceTestSupport.feeValue(feeName, value)]
                ),
            ]
        )
    }

    /// 取出寫入成功的結果
    ///
    /// - Parameter outcome: 費用項目寫入的結果
    /// - Returns: 寫入成功時的結果；被拒絕時為 `nil`
    func writtenResult(_ outcome: FeeItemWriteOutcome) -> FeeItemWriteResult? {
        switch outcome {
        case .written(let result):
            result

        case .rejected:
            nil
        }
    }

    /// 建立固定金額的費用項目
    ///
    /// - Parameters:
    ///   - name: 費用項目名稱
    ///   - value: 預設金額
    /// - Returns: 固定金額費用項目
    func fixedItem(_ name: String, _ value: Decimal) -> FeeItemInfo {
        FeeItemInfo.fixture(name: name, calculation: .fixedAmount, defaultValue: value)
    }

    /// 以名稱的字典序排列費用項目，供比較不依賴主檔排序的清單
    ///
    /// - Parameter feeItems: 要排列的費用項目
    /// - Returns: 依名稱字典序排列的費用項目
    func sortedByName(_ feeItems: [FeeItemInfo]) -> [FeeItemInfo] {
        feeItems.sorted { lhs, rhs in lhs.name < rhs.name }
    }
}
