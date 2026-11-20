//
//  LookupServiceOrderSourceCascadeTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/11/18.
//

import Foundation
import SwiftData
import Testing

@testable import BuyLedger

/// `LookupService` 的單元測試，涵蓋訂單來源改名與合併 (含資料庫有同名多筆記錄的情形)、
/// 付款方式編輯改名與刪除，以及刪除訂單來源時連動訂單來源設定與訂單
struct LookupServiceOrderSourceCascadeTests {

    // MARK: - Properties

    /// 自身費用與組合跨位置的兩種衝突：保留既有名稱那邊的位置與數值，捨棄被併入那邊的
    private static let crossPositionExamples: [CrossPositionExample] = [
        CrossPositionExample(
            existing: OrderSourceInfo.fixture(
                name: "蝦皮",
                fees: [LookupServiceTestSupport.feeValue("平台手續費", "0.05")]
            ),
            renamed: OrderSourceInfo.fixture(
                name: "蝦皮商城",
                acceptedPaymentMethods: [
                    AcceptedPaymentMethod(
                        paymentMethodName: "信用卡",
                        fees: [LookupServiceTestSupport.feeValue("平台手續費", "0.01")]
                    ),
                ]
            ),
            expected: OrderSourceInfo.fixture(
                name: "蝦皮",
                fees: [LookupServiceTestSupport.feeValue("平台手續費", "0.05")],
                acceptedPaymentMethods: [
                    AcceptedPaymentMethod(paymentMethodName: "信用卡", fees: []),
                ]
            )
        ),
        CrossPositionExample(
            existing: OrderSourceInfo.fixture(
                name: "蝦皮",
                acceptedPaymentMethods: [
                    AcceptedPaymentMethod(
                        paymentMethodName: "信用卡",
                        fees: [LookupServiceTestSupport.feeValue("平台手續費", "0.02")]
                    ),
                ]
            ),
            renamed: OrderSourceInfo.fixture(
                name: "蝦皮商城",
                fees: [LookupServiceTestSupport.feeValue("平台手續費", "0.06")]
            ),
            expected: OrderSourceInfo.fixture(
                name: "蝦皮",
                fees: [],
                acceptedPaymentMethods: [
                    AcceptedPaymentMethod(
                        paymentMethodName: "信用卡",
                        fees: [LookupServiceTestSupport.feeValue("平台手續費", "0.02")]
                    ),
                ]
            )
        ),
    ]

    /// 訂單上來源為訂單來源的平台手續費快照
    private let platformEntry = OrderFeeEntry(
        name: "平台手續費",
        calculation: .rate,
        rateBase: .chargedAmount,
        rounding: .unrounded,
        value: Decimal.literal("0.05"),
        origin: .orderSource
    )

    // spectra-scenario: lookup-management / Renaming without a collision keeps the configuration
    /// 驗證蝦皮 (平台手續費 5%、接受信用卡) 改名為蝦皮購物後，設定保留，引用蝦皮的訂單改引用蝦皮購物
    ///
    /// - Throws: 資料庫讀寫失敗時丟出 `PersistenceError`
    @Test
    func updateOrderSource_改名成不存在的名稱_保留設定且訂單改引用新名稱() async throws {
        // Given
        let database = BuyLedgerDatabaseTestSupport.makeInMemoryDatabase()
        let service = LookupServiceTestSupport.makeService(database: database)
        let shopee = OrderSourceInfo.fixture(
            name: "蝦皮",
            fees: [LookupServiceTestSupport.feeValue("平台手續費", "0.05")],
            acceptedPaymentMethods: [AcceptedPaymentMethod(paymentMethodName: "信用卡", fees: [])]
        )
        try await seed(service: service, paymentMethods: ["信用卡"], orderSources: [shopee])
        let orderA = LedgerOrder.fixture(id: "A", orderSource: "蝦皮", feeEntries: [platformEntry])
        let orderB = LedgerOrder.fixture(id: "B", orderSource: "IG")
        try await OrderServiceTestSupport.seed([orderA, orderB], database: database)
        let renamed = OrderSourceInfo.fixture(
            name: "蝦皮購物",
            fees: shopee.fees,
            acceptedPaymentMethods: shopee.acceptedPaymentMethods
        )

        // When
        let outcome = try await service.updateOrderSource("蝦皮", renamed, .refuse)

        // Then
        let readBack = await service.fetchCatalog().catalog
        let storedA = try await OrderServiceTestSupport.fetchOrder(id: "A", from: database)
        let storedB = try await OrderServiceTestSupport.fetchOrder(id: "B", from: database)
        #expect(outcome == .written(readBack))
        #expect(readBack.orderSourceInfos == [renamed])
        #expect(
            storedA == LedgerOrder.fixture(
                id: "A",
                orderSource: "蝦皮購物",
                feeEntries: [platformEntry]
            )
        )
        #expect(storedB == orderB)
    }

    /// 驗證訂單來源改名時，引用舊名的訂單只改訂單來源欄位，照片與其他欄位保持不變
    ///
    /// - Throws: 資料庫讀寫失敗時丟出 `PersistenceError`
    @Test
    func updateOrderSource_改名_訂單照片與其他欄位保持不變() async throws {
        // Given
        let database = BuyLedgerDatabaseTestSupport.makeInMemoryDatabase()
        let service = LookupServiceTestSupport.makeService(database: database)
        let photo = Data([0xFF, 0xD8, 0xFF, 0xE0, 0x20])
        try await seed(service: service, paymentMethods: [], orderSources: [.fixture(name: "蝦皮")])
        let order = LedgerOrder.fixture(id: "PHOTO", orderSource: "蝦皮", photos: [photo])
        try await OrderServiceTestSupport.seed([order], database: database)

        // When
        _ = try await service.updateOrderSource("蝦皮", .fixture(name: "蝦皮購物"), .refuse)

        // Then
        let stored = try #require(
            try await OrderServiceTestSupport.fetchOrder(id: "PHOTO", from: database)
        )
        #expect(stored == LedgerOrder.fixture(id: "PHOTO", orderSource: "蝦皮購物", photos: [photo]))
        #expect(stored.photos == [photo])
    }

    /// 驗證空白名稱在服務端被拒絕，既有訂單來源與訂單引用都不變
    ///
    /// - Throws: 資料庫讀寫失敗時丟出 `PersistenceError`
    @Test
    func updateOrderSource_名稱為空白_拒絕並保留原主檔與訂單() async throws {
        // Given
        let database = BuyLedgerDatabaseTestSupport.makeInMemoryDatabase()
        let service = LookupServiceTestSupport.makeService(database: database)
        try await seed(service: service, paymentMethods: [], orderSources: [.fixture(name: "蝦皮")])
        let order = LedgerOrder.fixture(id: "BLANK", orderSource: "蝦皮")
        try await OrderServiceTestSupport.seed([order], database: database)

        // When
        let outcome = try await service.updateOrderSource("蝦皮", .fixture(name: "  \n "), .refuse)

        // Then
        let readBack = await service.fetchCatalog().catalog
        #expect(outcome == .rejected(.emptyName))
        #expect(readBack.orderSourceInfos == [.fixture(name: "蝦皮")])
        let stored = try #require(
            try await OrderServiceTestSupport.fetchOrder(id: "BLANK", from: database)
        )
        #expect(stored == order)
    }

    /// 驗證訂單來源名稱未變時只寫入設定，引用它的訂單與照片保持不變
    ///
    /// - Throws: 資料庫讀寫失敗時丟出 `PersistenceError`
    @Test
    func updateOrderSource_名稱未變_只寫入設定且訂單與照片不變() async throws {
        // Given
        let database = BuyLedgerDatabaseTestSupport.makeInMemoryDatabase()
        let service = LookupServiceTestSupport.makeService(database: database)
        let photo = Data([0xA0, 0xA1])
        try await seed(service: service, paymentMethods: [], orderSources: [.fixture(name: "蝦皮")])
        let order = LedgerOrder.fixture(id: "SAME", orderSource: "蝦皮", photos: [photo])
        try await OrderServiceTestSupport.seed([order], database: database)

        // When
        let outcome = try await service.updateOrderSource("蝦皮", .fixture(name: "蝦皮"), .refuse)

        // Then
        let readBack = await service.fetchCatalog().catalog
        #expect(outcome == .written(readBack))
        #expect(readBack.orderSourceInfos == [.fixture(name: "蝦皮")])
        let stored = try #require(
            try await OrderServiceTestSupport.fetchOrder(id: "SAME", from: database)
        )
        #expect(stored == order)
    }

    /// 驗證資料庫有兩筆同名訂單來源記錄時改名，兩筆都改成新名稱並套用送出的設定，沒有留下舊名稱
    ///
    /// - Throws: 資料庫讀寫失敗時丟出 `PersistenceError`
    @Test
    func updateOrderSource_改名且有兩筆同名記錄_兩筆都改成新名稱並套用設定() async throws {
        // Given
        let database = BuyLedgerDatabaseTestSupport.makeInMemoryDatabase()
        let service = LookupServiceTestSupport.makeService(database: database)
        try await seed(service: service, paymentMethods: ["信用卡"], orderSources: [])
        let first = OrderSourceInfo.fixture(
            name: "蝦皮",
            fees: [LookupServiceTestSupport.feeValue("平台手續費", "0.05")]
        )
        let second = OrderSourceInfo.fixture(
            name: "蝦皮",
            fees: [LookupServiceTestSupport.feeValue("平台手續費", "0.03")],
            acceptedPaymentMethods: [AcceptedPaymentMethod(paymentMethodName: "信用卡", fees: [])]
        )
        try await insertOrderSources([first, second], into: database)
        let submitted = OrderSourceInfo.fixture(
            name: "Shopee",
            fees: [LookupServiceTestSupport.feeValue("平台手續費", "0.07")],
            acceptedPaymentMethods: [
                AcceptedPaymentMethod(
                    paymentMethodName: "信用卡",
                    fees: [LookupServiceTestSupport.feeValue("金流手續費", "0.02")]
                ),
            ]
        )

        // When
        let outcome = try await service.updateOrderSource("蝦皮", submitted, .refuse)

        // Then
        let readBack = await service.fetchCatalog().catalog
        let stored = try await fetchStoredOrderSources(from: database)
        #expect(outcome == .written(readBack))
        #expect(readBack.orderSourceInfos == [submitted, submitted])
        #expect(stored == [submitted, submitted])
    }

    /// 驗證資料庫有兩筆同名訂單來源記錄 (設定不同) 且名稱未變時，兩筆都帶送出的設定
    ///
    /// - Throws: 資料庫讀寫失敗時丟出 `PersistenceError`
    @Test
    func updateOrderSource_名稱未變且有兩筆同名記錄_兩筆都套用設定() async throws {
        // Given
        let database = BuyLedgerDatabaseTestSupport.makeInMemoryDatabase()
        let service = LookupServiceTestSupport.makeService(database: database)
        try await seed(service: service, paymentMethods: ["信用卡"], orderSources: [])
        let first = OrderSourceInfo.fixture(
            name: "蝦皮",
            fees: [LookupServiceTestSupport.feeValue("平台手續費", "0.05")]
        )
        let second = OrderSourceInfo.fixture(
            name: "蝦皮",
            fees: [LookupServiceTestSupport.feeValue("平台手續費", "0.03")],
            acceptedPaymentMethods: [
                AcceptedPaymentMethod(
                    paymentMethodName: "信用卡",
                    fees: [LookupServiceTestSupport.feeValue("金流手續費", "0.01")]
                ),
            ]
        )
        try await insertOrderSources([first, second], into: database)
        let submitted = OrderSourceInfo.fixture(
            name: "蝦皮",
            fees: [LookupServiceTestSupport.feeValue("平台手續費", "0.07")],
            acceptedPaymentMethods: [
                AcceptedPaymentMethod(
                    paymentMethodName: "信用卡",
                    fees: [LookupServiceTestSupport.feeValue("金流手續費", "0.02")]
                ),
            ]
        )

        // When
        let outcome = try await service.updateOrderSource("蝦皮", submitted, .refuse)

        // Then
        let readBack = await service.fetchCatalog().catalog
        let stored = try await fetchStoredOrderSources(from: database)
        #expect(outcome == .written(readBack))
        #expect(readBack.orderSourceInfos == [submitted, submitted])
        #expect(stored == [submitted, submitted])
    }

    // spectra-scenario: lookup-management / Declining the merge changes nothing
    /// 驗證蝦皮商城改名為既有的蝦皮且處理方式為拒絕時，回傳名稱已存在，兩個訂單來源、設定與訂單都不變
    ///
    /// - Throws: 資料庫讀寫失敗時丟出 `PersistenceError`
    @Test
    func updateOrderSource_撞名且政策為拒絕_回傳名稱已存在且全部不變() async throws {
        // Given
        let database = BuyLedgerDatabaseTestSupport.makeInMemoryDatabase()
        let service = LookupServiceTestSupport.makeService(database: database)
        let existing = OrderSourceInfo.fixture(
            name: "蝦皮",
            fees: [LookupServiceTestSupport.feeValue("平台手續費", "0.05")]
        )
        let mall = OrderSourceInfo.fixture(
            name: "蝦皮商城",
            fees: [LookupServiceTestSupport.feeValue("平台手續費", "0.06")]
        )
        try await seed(service: service, paymentMethods: [], orderSources: [existing, mall])
        let orderA = LedgerOrder.fixture(id: "A", orderSource: "蝦皮商城")
        let orderB = LedgerOrder.fixture(id: "B", orderSource: "蝦皮")
        try await OrderServiceTestSupport.seed([orderA, orderB], database: database)
        let renamed = OrderSourceInfo.fixture(name: "蝦皮", fees: mall.fees)

        // When
        let outcome = try await service.updateOrderSource("蝦皮商城", renamed, .refuse)

        // Then
        let readBack = await service.fetchCatalog().catalog
        let storedA = try await OrderServiceTestSupport.fetchOrder(id: "A", from: database)
        let storedB = try await OrderServiceTestSupport.fetchOrder(id: "B", from: database)
        #expect(outcome == .rejected(.nameAlreadyUsed))
        #expect(
            readBack.orderSourceInfos.sorted { lhs, rhs in lhs.name < rhs.name }
                == [existing, mall].sorted { lhs, rhs in lhs.name < rhs.name }
        )
        #expect(storedA == orderA)
        #expect(storedB == orderB)
    }

    // spectra-scenario: lookup-management / Merging order sources takes the union
    /// 驗證蝦皮商城改名為蝦皮並確認合併後，設定取聯集且衝突以既有的蝦皮為準，蝦皮商城的訂單改引用蝦皮
    ///
    /// - Throws: 資料庫讀寫失敗時丟出 `PersistenceError`
    @Test
    func updateOrderSource_合併_設定取聯集且訂單改引用既有名稱() async throws {
        // Given
        let database = BuyLedgerDatabaseTestSupport.makeInMemoryDatabase()
        let service = LookupServiceTestSupport.makeService(database: database)
        let existing = OrderSourceInfo.fixture(
            name: "蝦皮",
            fees: [LookupServiceTestSupport.feeValue("平台手續費", "0.05")],
            acceptedPaymentMethods: [
                AcceptedPaymentMethod(
                    paymentMethodName: "信用卡",
                    fees: [LookupServiceTestSupport.feeValue("金流手續費", "0.02")]
                ),
            ]
        )
        let mallFees = [LookupServiceTestSupport.feeValue("平台手續費", "0.06")]
        let mallAccepted = [
            AcceptedPaymentMethod(
                paymentMethodName: "信用卡",
                fees: [LookupServiceTestSupport.feeValue("金流手續費", "0.025")]
            ),
            AcceptedPaymentMethod(
                paymentMethodName: "蝦皮錢包",
                fees: [LookupServiceTestSupport.feeValue("金流手續費", "0.01")]
            ),
        ]
        let mall = OrderSourceInfo.fixture(
            name: "蝦皮商城",
            fees: mallFees,
            acceptedPaymentMethods: mallAccepted
        )
        try await seed(
            service: service,
            paymentMethods: ["信用卡", "蝦皮錢包"],
            orderSources: [existing, mall]
        )
        let order = LedgerOrder.fixture(id: "A", orderSource: "蝦皮商城")
        try await OrderServiceTestSupport.seed([order], database: database)
        let submitted = OrderSourceInfo.fixture(
            name: "蝦皮",
            fees: mallFees,
            acceptedPaymentMethods: mallAccepted
        )

        // When
        let outcome = try await service.updateOrderSource("蝦皮商城", submitted, .merge)

        // Then
        let readBack = await service.fetchCatalog().catalog
        let storedOrder = try await OrderServiceTestSupport.fetchOrder(id: "A", from: database)
        #expect(outcome == .written(readBack))
        #expect(
            readBack.orderSourceInfos == [
                OrderSourceInfo.fixture(
                    name: "蝦皮",
                    fees: [LookupServiceTestSupport.feeValue("平台手續費", "0.05")],
                    acceptedPaymentMethods: [
                        AcceptedPaymentMethod(
                            paymentMethodName: "信用卡",
                            fees: [LookupServiceTestSupport.feeValue("金流手續費", "0.02")]
                        ),
                        AcceptedPaymentMethod(
                            paymentMethodName: "蝦皮錢包",
                            fees: [LookupServiceTestSupport.feeValue("金流手續費", "0.01")]
                        ),
                    ]
                ),
            ]
        )
        #expect(storedOrder == LedgerOrder.fixture(id: "A", orderSource: "蝦皮"))
    }

    // spectra-scenario: lookup-management / A payment method accepted by both sources gains the fees it lacks
    /// 驗證兩個來源都接受信用卡時，合併後信用卡保留既有的金流手續費 2%，並補上被併入那邊的包材費 10
    ///
    /// - Throws: 資料庫讀寫失敗時丟出 `PersistenceError`
    @Test
    func updateOrderSource_合併時兩邊接受同一付款方式_補上缺少的費用並保留既有數值() async throws {
        // Given
        let database = BuyLedgerDatabaseTestSupport.makeInMemoryDatabase()
        let service = LookupServiceTestSupport.makeService(database: database)
        let existing = OrderSourceInfo.fixture(
            name: "蝦皮",
            acceptedPaymentMethods: [
                AcceptedPaymentMethod(
                    paymentMethodName: "信用卡",
                    fees: [LookupServiceTestSupport.feeValue("金流手續費", "0.02")]
                ),
            ]
        )
        let mallAccepted = [
            AcceptedPaymentMethod(
                paymentMethodName: "信用卡",
                fees: [
                    LookupServiceTestSupport.feeValue("金流手續費", "0.025"),
                    LookupServiceTestSupport.feeValue("包材費", "10"),
                ]
            ),
        ]
        let mall = OrderSourceInfo.fixture(name: "蝦皮商城", acceptedPaymentMethods: mallAccepted)
        try await seed(service: service, paymentMethods: ["信用卡"], orderSources: [existing, mall])
        let submitted = OrderSourceInfo.fixture(name: "蝦皮", acceptedPaymentMethods: mallAccepted)

        // When
        let outcome = try await service.updateOrderSource("蝦皮商城", submitted, .merge)

        // Then
        let readBack = await service.fetchCatalog().catalog
        #expect(outcome == .written(readBack))
        #expect(
            readBack.orderSourceInfos == [
                OrderSourceInfo.fixture(
                    name: "蝦皮",
                    acceptedPaymentMethods: [
                        AcceptedPaymentMethod(
                            paymentMethodName: "信用卡",
                            fees: [
                                LookupServiceTestSupport.feeValue("金流手續費", "0.02"),
                                LookupServiceTestSupport.feeValue("包材費", "10"),
                            ]
                        ),
                    ]
                ),
            ]
        )
    }

    /// 驗證合併時自身費用與組合的同一費用項目一邊在自身、另一邊在組合，保留既有名稱那邊的位置與數值
    ///
    /// - Parameter example: 既有的訂單來源、被改名的訂單來源與預期合併後的設定
    /// - Throws: 資料庫讀寫失敗時丟出 `PersistenceError`
    @Test(arguments: LookupServiceOrderSourceCascadeTests.crossPositionExamples)
    func updateOrderSource_合併時同一費用項目跨位置_保留既有名稱那邊的位置與數值(example: CrossPositionExample) async throws {
        // Given
        let database = BuyLedgerDatabaseTestSupport.makeInMemoryDatabase()
        let service = LookupServiceTestSupport.makeService(database: database)
        try await seed(
            service: service,
            paymentMethods: ["信用卡"],
            orderSources: [example.existing, example.renamed]
        )
        let submitted = OrderSourceInfo.fixture(
            name: "蝦皮",
            fees: example.renamed.fees,
            acceptedPaymentMethods: example.renamed.acceptedPaymentMethods
        )

        // When
        let outcome = try await service.updateOrderSource("蝦皮商城", submitted, .merge)

        // Then
        let readBack = await service.fetchCatalog().catalog
        #expect(outcome == .written(readBack))
        #expect(readBack.orderSourceInfos == [example.expected])
    }

    /// 驗證合併時被改名那筆的設定取表單送出的值，不使用它已存的設定
    ///
    /// - Throws: 資料庫讀寫失敗時丟出 `PersistenceError`
    @Test
    func updateOrderSource_合併時以送出的設定為準_不使用被改名那筆已存的設定() async throws {
        // Given
        let database = BuyLedgerDatabaseTestSupport.makeInMemoryDatabase()
        let service = LookupServiceTestSupport.makeService(database: database)
        let existing = OrderSourceInfo.fixture(name: "蝦皮")
        let mall = OrderSourceInfo.fixture(
            name: "蝦皮商城",
            fees: [LookupServiceTestSupport.feeValue("包材費", "10")]
        )
        try await seed(service: service, paymentMethods: [], orderSources: [existing, mall])
        let submitted = OrderSourceInfo.fixture(name: "蝦皮", fees: [])

        // When
        let outcome = try await service.updateOrderSource("蝦皮商城", submitted, .merge)

        // Then
        let readBack = await service.fetchCatalog().catalog
        #expect(outcome == .written(readBack))
        #expect(readBack.orderSourceInfos == [OrderSourceInfo.fixture(name: "蝦皮", fees: [])])
    }

    /// 驗證合併到有兩筆同名記錄的訂單來源時，兩筆都寫入合併結果，被改名的記錄全部刪除
    ///
    /// - Throws: 資料庫讀寫失敗時丟出 `PersistenceError`
    /// - Note: 兩筆同名記錄的設定相同，合併基準不受讀取順序影響
    @Test
    func updateOrderSource_合併且既有名稱有兩筆同名記錄_兩筆都寫入合併結果() async throws {
        // Given
        let database = BuyLedgerDatabaseTestSupport.makeInMemoryDatabase()
        let service = LookupServiceTestSupport.makeService(database: database)
        try await seed(service: service, paymentMethods: ["信用卡"], orderSources: [])
        let existing = OrderSourceInfo.fixture(
            name: "蝦皮",
            fees: [LookupServiceTestSupport.feeValue("平台手續費", "0.05")],
            acceptedPaymentMethods: [
                AcceptedPaymentMethod(
                    paymentMethodName: "信用卡",
                    fees: [LookupServiceTestSupport.feeValue("金流手續費", "0.02")]
                ),
            ]
        )
        let submittedFees = [LookupServiceTestSupport.feeValue("平台手續費", "0.06")]
        let submittedAccepted = [
            AcceptedPaymentMethod(
                paymentMethodName: "信用卡",
                fees: [
                    LookupServiceTestSupport.feeValue("金流手續費", "0.025"),
                    LookupServiceTestSupport.feeValue("包材費", "10"),
                ]
            ),
        ]
        let mall = OrderSourceInfo.fixture(
            name: "蝦皮商城",
            fees: submittedFees,
            acceptedPaymentMethods: submittedAccepted
        )
        try await insertOrderSources([existing, existing, mall], into: database)
        let submitted = OrderSourceInfo.fixture(
            name: "蝦皮",
            fees: submittedFees,
            acceptedPaymentMethods: submittedAccepted
        )

        // When
        let outcome = try await service.updateOrderSource("蝦皮商城", submitted, .merge)

        // Then
        let readBack = await service.fetchCatalog().catalog
        let stored = try await fetchStoredOrderSources(from: database)
        let merged = OrderSourceInfo.fixture(
            name: "蝦皮",
            fees: [LookupServiceTestSupport.feeValue("平台手續費", "0.05")],
            acceptedPaymentMethods: [
                AcceptedPaymentMethod(
                    paymentMethodName: "信用卡",
                    fees: [
                        LookupServiceTestSupport.feeValue("金流手續費", "0.02"),
                        LookupServiceTestSupport.feeValue("包材費", "10"),
                    ]
                ),
            ]
        )
        #expect(outcome == .written(readBack))
        #expect(readBack.orderSourceInfos == [merged, merged])
        #expect(stored == [merged, merged])
    }

    // spectra-scenario: lookup-management / A failed configuration write leaves the source unchanged
    /// 驗證改名時儲存失敗 (交易主體之後保存被拒)，訂單來源維持原本的名稱與設定，訂單也維持原樣
    ///
    /// - Throws: 暫存資料庫建立或資料讀寫失敗時丟出錯誤；未取得錯誤時由 `#require` 丟出
    @Test
    func updateOrderSource_改名時儲存失敗_訂單來源維持原本的名稱與設定() async throws {
        // Given
        let fixture = try ResidueProbeModels.makeDiskFixture()
        defer {
            BuyLedgerDatabaseTestSupport.removeTemporaryDirectory(at: fixture.directoryURL)
        }
        let database = BuyLedgerDatabaseTestSupport.makeDatabase(with: fixture)
        let seedService = LookupServiceTestSupport.makeService(database: database)
        let shopee = OrderSourceInfo.fixture(
            name: "蝦皮",
            fees: [LookupServiceTestSupport.feeValue("平台手續費", "0.05")],
            acceptedPaymentMethods: [AcceptedPaymentMethod(paymentMethodName: "信用卡", fees: [])]
        )
        try await seed(service: seedService, paymentMethods: ["信用卡"], orderSources: [shopee])
        let order = LedgerOrder.fixture(id: "A", orderSource: "蝦皮")
        try await OrderServiceTestSupport.seed([order], database: database)
        let mockDatabase = MockBuyLedgerDatabase(database: database)
        mockDatabase.mode = .saveFailureAfterBody
        let failingService = LookupServiceTestSupport.makeService(database: mockDatabase)
        let renamed = OrderSourceInfo.fixture(
            name: "蝦皮購物",
            fees: shopee.fees,
            acceptedPaymentMethods: shopee.acceptedPaymentMethods
        )
        var actualError: PersistenceError?

        // When
        do {
            _ = try await failingService.updateOrderSource("蝦皮", renamed, .refuse)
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
        #expect(readBack.orderSourceInfos == [shopee])
        #expect(storedOrder == order)
    }

    /// 驗證付款方式編輯改名後，訂單來源的接受清單跟著改名，該付款方式底下的費用保留，沒有被刪掉
    ///
    /// - Throws: 資料庫讀寫失敗時丟出 `PersistenceError`；未取得編輯結果時由 `#require` 丟出
    @Test
    func applyPaymentMethodEdit_改名_接受清單跟著改名且費用保留() async throws {
        // Given
        let database = BuyLedgerDatabaseTestSupport.makeInMemoryDatabase()
        let service = LookupServiceTestSupport.makeService(database: database)
        try await seed(
            service: service,
            paymentMethods: ["信用卡"],
            orderSources: [
                OrderSourceInfo.fixture(
                    name: "蝦皮",
                    acceptedPaymentMethods: [
                        AcceptedPaymentMethod(
                            paymentMethodName: "信用卡",
                            fees: [LookupServiceTestSupport.feeValue("金流手續費", "0.02")]
                        ),
                    ]
                ),
            ]
        )
        let order = LedgerOrder.fixture(id: "A", paymentMethod: "信用卡")
        try await OrderServiceTestSupport.seed([order], database: database)

        // When
        let result = try await service.applyPaymentMethodEdit("信用卡", "刷卡", .none)

        // Then
        let edit = try #require(result)
        #expect(
            edit.catalog.orderSourceInfos == [
                OrderSourceInfo.fixture(
                    name: "蝦皮",
                    acceptedPaymentMethods: [
                        AcceptedPaymentMethod(
                            paymentMethodName: "刷卡",
                            fees: [LookupServiceTestSupport.feeValue("金流手續費", "0.02")]
                        ),
                    ]
                ),
            ]
        )
        #expect(edit.catalog.paymentMethods == [PaymentMethodInfo(name: "刷卡", flags: .none)])
        #expect(edit.affectedOrders.map(\.id) == ["A"])
    }

    /// 驗證付款方式改名後接受清單出現兩筆同名時，保留既有名稱那筆與它的費用，移除舊名稱那筆
    ///
    /// - Throws: 資料庫讀寫失敗時丟出 `PersistenceError`；未取得編輯結果時由 `#require` 丟出
    @Test
    func applyPaymentMethodEdit_改名後接受清單兩筆同名_保留既有名稱的費用() async throws {
        // Given
        let database = BuyLedgerDatabaseTestSupport.makeInMemoryDatabase()
        let service = LookupServiceTestSupport.makeService(database: database)
        try await seed(
            service: service,
            paymentMethods: ["信用卡", "刷卡"],
            orderSources: [
                OrderSourceInfo.fixture(
                    name: "蝦皮",
                    acceptedPaymentMethods: [
                        AcceptedPaymentMethod(
                            paymentMethodName: "信用卡",
                            fees: [LookupServiceTestSupport.feeValue("金流手續費", "0.02")]
                        ),
                        AcceptedPaymentMethod(
                            paymentMethodName: "刷卡",
                            fees: [LookupServiceTestSupport.feeValue("金流手續費", "0.05")]
                        ),
                    ]
                ),
            ]
        )

        // When
        let result = try await service.applyPaymentMethodEdit("信用卡", "刷卡", .none)

        // Then
        let edit = try #require(result)
        #expect(
            edit.catalog.orderSourceInfos == [
                OrderSourceInfo.fixture(
                    name: "蝦皮",
                    acceptedPaymentMethods: [
                        AcceptedPaymentMethod(
                            paymentMethodName: "刷卡",
                            fees: [LookupServiceTestSupport.feeValue("金流手續費", "0.05")]
                        ),
                    ]
                ),
            ]
        )
    }

    // spectra-scenario: order-fee-items / Deleting a payment method removes it from accepted lists
    /// 驗證刪除官網接受的 LINE Pay 後，官網不再接受它，使用 LINE Pay 的訂單保留原本的付款方式與費用
    ///
    /// - Throws: 資料庫讀寫失敗時丟出 `PersistenceError`
    @Test
    func removeItem_刪除付款方式_從接受清單移除且訂單保留付款方式與費用() async throws {
        // Given
        let database = BuyLedgerDatabaseTestSupport.makeInMemoryDatabase()
        let service = LookupServiceTestSupport.makeService(database: database)
        try await seed(
            service: service,
            paymentMethods: ["LINE Pay", "信用卡"],
            orderSources: [
                OrderSourceInfo.fixture(
                    name: "官網",
                    acceptedPaymentMethods: [
                        AcceptedPaymentMethod(
                            paymentMethodName: "LINE Pay",
                            fees: [LookupServiceTestSupport.feeValue("金流手續費", "0.01")]
                        ),
                        AcceptedPaymentMethod(paymentMethodName: "信用卡", fees: []),
                    ]
                ),
            ]
        )
        let paymentEntry = OrderFeeEntry(
            name: "金流手續費",
            calculation: .rate,
            rateBase: .chargedAmount,
            rounding: .unrounded,
            value: Decimal.literal("0.01"),
            origin: .paymentMethod
        )
        let order = LedgerOrder.fixture(
            id: "A",
            orderSource: "官網",
            paymentMethod: "LINE Pay",
            feeEntries: [paymentEntry]
        )
        try await OrderServiceTestSupport.seed([order], database: database)

        // When
        let catalog = try await service.removeItem(.paymentMethod, "LINE Pay")

        // Then
        let storedOrder = try await OrderServiceTestSupport.fetchOrder(id: "A", from: database)
        #expect(
            catalog.orderSourceInfos == [
                OrderSourceInfo.fixture(
                    name: "官網",
                    acceptedPaymentMethods: [
                        AcceptedPaymentMethod(paymentMethodName: "信用卡", fees: []),
                    ]
                ),
            ]
        )
        #expect(catalog.paymentMethods == [PaymentMethodInfo(name: "信用卡", flags: .none)])
        #expect(storedOrder == order)
    }

    /// 驗證刪除訂單來源後，它的設定一併消失，既有訂單保留原本的訂單來源與費用
    ///
    /// - Throws: 資料庫讀寫失敗時丟出 `PersistenceError`
    @Test
    func removeItem_刪除訂單來源_設定一併刪除且訂單保留() async throws {
        // Given
        let database = BuyLedgerDatabaseTestSupport.makeInMemoryDatabase()
        let service = LookupServiceTestSupport.makeService(database: database)
        try await seed(
            service: service,
            paymentMethods: ["信用卡"],
            orderSources: [
                OrderSourceInfo.fixture(
                    name: "蝦皮",
                    fees: [LookupServiceTestSupport.feeValue("平台手續費", "0.05")],
                    acceptedPaymentMethods: [
                        AcceptedPaymentMethod(paymentMethodName: "信用卡", fees: []),
                    ]
                ),
            ]
        )
        let order = LedgerOrder.fixture(id: "A", orderSource: "蝦皮", feeEntries: [platformEntry])
        try await OrderServiceTestSupport.seed([order], database: database)

        // When
        let catalog = try await service.removeItem(.orderSource, "蝦皮")

        // Then
        let storedOrder = try await OrderServiceTestSupport.fetchOrder(id: "A", from: database)
        #expect(catalog.orderSourceInfos.isEmpty)
        #expect(storedOrder == order)
    }
}

// MARK: - Nested Types

extension LookupServiceOrderSourceCascadeTests {

    /// 一組跨位置衝突的測試資料
    struct CrossPositionExample: Sendable {

        /// 既有名稱 (蝦皮) 的訂單來源與設定
        let existing: OrderSourceInfo

        /// 被改名 (蝦皮商城) 的訂單來源與設定，合併時也是表單送出的設定
        let renamed: OrderSourceInfo

        /// 預期合併後的訂單來源，名稱為既有名稱
        let expected: OrderSourceInfo
    }
}

// MARK: - Private Method

private extension LookupServiceOrderSourceCascadeTests {

    /// 以服務寫入測試需要的費用項目、付款方式與訂單來源設定
    ///
    /// - Parameters:
    ///   - service: 要寫入的主檔 Service
    ///   - paymentMethods: 要建立的付款方式名稱，旗標全關
    ///   - orderSources: 要建立並設定的訂單來源
    /// - Throws: 資料庫寫入失敗時丟出 `PersistenceError`
    /// - Note: 平台手續費、金流手續費 (比例) 與包材費 (固定金額) 三個費用項目固定寫入，
    ///   訂單來源的設定必須只引用它們與 `paymentMethods`
    func seed(
        service: LookupService,
        paymentMethods: [String],
        orderSources: [OrderSourceInfo]
    ) async throws {
        for name in ["平台手續費", "金流手續費"] {
            _ = try await service.addFeeItem(
                FeeItemInfo.fixture(
                    name: name,
                    calculation: .rate,
                    rateBase: .chargedAmount,
                    rounding: .unrounded
                )
            )
        }
        _ = try await service.addFeeItem(
            FeeItemInfo.fixture(name: "包材費", calculation: .fixedAmount)
        )
        for name in paymentMethods {
            _ = try await service.addItem(
                .paymentMethod,
                LookupItemAddition(name: name, flags: .none)
            )
        }
        for orderSource in orderSources {
            _ = try await service.addItem(
                .orderSource,
                LookupItemAddition(name: orderSource.name, flags: .none)
            )
            _ = try await service.updateOrderSource(orderSource.name, orderSource, .refuse)
        }
    }

    /// 直接在資料庫插入訂單來源記錄，名稱可重複，用來建立資料表沒有唯一性約束時的同名記錄
    ///
    /// - Parameters:
    ///   - orderSources: 要插入的訂單來源與設定，每個元素插入一筆記錄
    ///   - database: 要插入記錄的資料庫
    /// - Throws: 資料庫寫入失敗時丟出 `PersistenceError`
    func insertOrderSources(
        _ orderSources: [OrderSourceInfo],
        into database: any BuyLedgerDatabaseProtocol
    ) async throws(PersistenceError) {
        try await database.write { context throws(PersistenceError) in
            for orderSource in orderSources {
                let record = OrderSourceRecord(name: orderSource.name)
                record.fees = orderSource.fees.map {
                    PersistedFeeItemValue(feeItemName: $0.feeItemName, value: $0.value)
                }
                record.acceptedPaymentMethods = orderSource.acceptedPaymentMethods.map {
                    PersistedAcceptedPaymentMethod(
                        paymentMethodName: $0.paymentMethodName,
                        fees: $0.fees.map {
                            PersistedFeeItemValue(feeItemName: $0.feeItemName, value: $0.value)
                        }
                    )
                }
                context.insert(record)
            }
        }
    }

    /// 以新的 Database read context 讀回全部訂單來源記錄，同名記錄各自保留一筆
    ///
    /// - Parameter database: 要讀取的資料庫
    /// - Returns: 每筆記錄的名稱與設定，依資料庫回傳的順序排列
    /// - Throws: 查詢失敗時丟出 `PersistenceError.fetchFailed(underlying:)`
    func fetchStoredOrderSources(
        from database: any BuyLedgerDatabaseProtocol
    ) async throws(PersistenceError) -> [OrderSourceInfo] {
        try await database.read { context throws(PersistenceError) in
            let records = try PersistenceError.mapFetch {
                try context.fetch(FetchDescriptor<OrderSourceRecord>())
            }
            return records.map {
                OrderSourceInfo(
                    name: $0.name,
                    fees: $0.fees.map {
                        FeeItemValue(feeItemName: $0.feeItemName, value: $0.value)
                    },
                    acceptedPaymentMethods: $0.acceptedPaymentMethods.map {
                        AcceptedPaymentMethod(
                            paymentMethodName: $0.paymentMethodName,
                            fees: $0.fees.map {
                                FeeItemValue(feeItemName: $0.feeItemName, value: $0.value)
                            }
                        )
                    }
                )
            }
        }
    }
}
