//
//  LookupServiceOrderSourceConfigurationTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/11/18.
//

import Foundation
import SwiftData
import Testing

@testable import BuyLedger

/// `LookupService` 的單元測試，涵蓋訂單來源設定的整筆寫入、設定不變式的拒絕，以及選擇器新增付款方式的單一寫入
struct LookupServiceOrderSourceConfigurationTests {

    // MARK: - Properties

    /// 設定違反不變式而被拒絕的情況，每筆只違反一條，預期的違規原因不同
    private static let rejectedConfigurationExamples: [RejectedConfigurationExample] = [
        RejectedConfigurationExample(
            edited: OrderSourceInfo.fixture(
                name: "蝦皮",
                fees: [
                    FeeItemValue(feeItemName: "平台手續費", value: 1),
                    FeeItemValue(feeItemName: "平台手續費", value: 2),
                ]
            ),
            expectedViolation: .duplicateFeeItem(feeItemName: "平台手續費")
        ),
        RejectedConfigurationExample(
            edited: OrderSourceInfo.fixture(
                name: "蝦皮",
                acceptedPaymentMethods: [
                    AcceptedPaymentMethod(
                        paymentMethodName: "信用卡",
                        fees: [
                            FeeItemValue(feeItemName: "金流手續費", value: 1),
                            FeeItemValue(feeItemName: "金流手續費", value: 2),
                        ]
                    ),
                ]
            ),
            expectedViolation: .duplicateFeeItem(feeItemName: "金流手續費")
        ),
        RejectedConfigurationExample(
            edited: OrderSourceInfo.fixture(
                name: "蝦皮",
                acceptedPaymentMethods: [
                    AcceptedPaymentMethod(paymentMethodName: "信用卡", fees: []),
                    AcceptedPaymentMethod(paymentMethodName: "信用卡", fees: []),
                ]
            ),
            expectedViolation: .duplicateAcceptedPaymentMethod(paymentMethodName: "信用卡")
        ),
        RejectedConfigurationExample(
            edited: OrderSourceInfo.fixture(
                name: "蝦皮",
                fees: [FeeItemValue(feeItemName: "不存在的費用", value: 1)]
            ),
            expectedViolation: .unknownFeeItem(feeItemName: "不存在的費用")
        ),
        RejectedConfigurationExample(
            edited: OrderSourceInfo.fixture(
                name: "蝦皮",
                acceptedPaymentMethods: [
                    AcceptedPaymentMethod(paymentMethodName: "不存在的付款方式", fees: []),
                ]
            ),
            expectedViolation: .unknownPaymentMethod(paymentMethodName: "不存在的付款方式")
        ),
        RejectedConfigurationExample(
            edited: OrderSourceInfo.fixture(
                name: "蝦皮",
                fees: [
                    FeeItemValue(feeItemName: "平台手續費", value: Decimal.literal("1.5")),
                ]
            ),
            expectedViolation: .invalidValue(feeItemName: "平台手續費")
        ),
        RejectedConfigurationExample(
            edited: OrderSourceInfo.fixture(
                name: "蝦皮",
                fees: [FeeItemValue(feeItemName: "包材費", value: -1)]
            ),
            expectedViolation: .invalidValue(feeItemName: "包材費")
        ),
    ]

    /// 已成立訂單的 5% 平台手續費快照，主檔與設定改動後仍應保留
    private let snapshotOrder = LedgerOrder.fixture(
        id: "RATE-SNAPSHOT",
        chargedAmount: 1770,
        orderSource: "蝦皮",
        photos: [Data([0x01, 0x02])],
        feeEntries: [
            OrderFeeEntry(
                name: "平台手續費",
                calculation: .rate,
                rateBase: .chargedAmount,
                rounding: .roundUp,
                value: Decimal.literal("0.05"),
                origin: .orderSource
            ),
        ]
    )

    // spectra-scenario: lookup-management / Configure a platform fee and an accepted payment method
    /// 驗證蝦皮加入平台手續費 5%，並接受信用卡搭配金流手續費 2% 後，整份設定一起寫入
    ///
    /// - Throws: 資料庫讀寫失敗時丟出 `PersistenceError`
    @Test
    func updateOrderSource_設定平台費與接受的付款方式_整份設定寫入() async throws {
        // Given
        let service = try await makeSeededService()
        let edited = OrderSourceInfo.fixture(
            name: "蝦皮",
            fees: [
                FeeItemValue(feeItemName: "平台手續費", value: Decimal.literal("0.05")),
            ],
            acceptedPaymentMethods: [
                AcceptedPaymentMethod(
                    paymentMethodName: "信用卡",
                    fees: [
                        FeeItemValue(feeItemName: "金流手續費", value: Decimal.literal("0.02")),
                    ]
                ),
            ]
        )

        // When
        let outcome = try await service.updateOrderSource("蝦皮", edited, .refuse)

        // Then
        let readBack = await service.fetchCatalog().catalog
        #expect(outcome == .written(readBack))
        #expect(
            readBack.orderSourceInfos == [
                OrderSourceInfo(
                    name: "蝦皮",
                    fees: [
                        FeeItemValue(feeItemName: "平台手續費", value: Decimal.literal("0.05")),
                    ],
                    acceptedPaymentMethods: [
                        AcceptedPaymentMethod(
                            paymentMethodName: "信用卡",
                            fees: [
                                FeeItemValue(feeItemName: "金流手續費", value: Decimal.literal("0.02")),
                            ]
                        ),
                    ]
                ),
            ]
        )
    }

    // spectra-scenario: order-fee-items / Changing a fee item's rate leaves existing orders unchanged
    /// 驗證主檔的預設比例改成 6% 後，已成立訂單的 5% 快照與蝦皮原設定都保留
    ///
    /// - Throws: 資料庫讀寫失敗時丟出錯誤
    @Test
    func updateFeeItem_只改預設費率_既有訂單與訂單來源費率不變() async throws {
        // Given
        let database = BuyLedgerDatabaseTestSupport.makeInMemoryDatabase()
        let service = try await makeRateService(database: database)
        let edited = FeeItemInfo.fixture(
            name: "平台手續費",
            calculation: .rate,
            rateBase: .chargedAmount,
            rounding: .roundUp,
            defaultValue: Decimal.literal("0.06")
        )

        // When
        _ = try await service.updateFeeItem("平台手續費", edited, .refuse)

        // Then
        let catalog = await service.fetchCatalog().catalog
        let stored = try await OrderServiceTestSupport.fetchOrder(
            id: "RATE-SNAPSHOT",
            from: database
        )
        #expect(stored == snapshotOrder)
        #expect(catalog.feeItems.first { $0.name == "平台手續費" } == edited)
        #expect(
            catalog.orderSourceInfos.first { $0.name == "蝦皮" }?.fees == [
                FeeItemValue(feeItemName: "平台手續費", value: Decimal.literal("0.05")),
            ]
        )
    }

    // spectra-scenario: order-fee-items / Changing a fee item's rate leaves existing orders unchanged
    /// 驗證蝦皮設定與主檔預設比例都改成 6% 後，已成立訂單仍完整保留 5% 快照與照片
    ///
    /// - Throws: 資料庫讀寫失敗時丟出錯誤
    @Test
    func updateOrderSource_主檔與來源費率改成百分之六_既有訂單仍保留原快照() async throws {
        // Given
        let database = BuyLedgerDatabaseTestSupport.makeInMemoryDatabase()
        let service = try await makeRateService(database: database)
        _ = try await service.updateFeeItem(
            "平台手續費",
            FeeItemInfo.fixture(
                name: "平台手續費",
                calculation: .rate,
                rateBase: .chargedAmount,
                rounding: .roundUp,
                defaultValue: Decimal.literal("0.06")
            ),
            .refuse
        )
        let edited = OrderSourceInfo.fixture(
            name: "蝦皮",
            fees: [FeeItemValue(feeItemName: "平台手續費", value: Decimal.literal("0.06"))]
        )

        // When
        _ = try await service.updateOrderSource("蝦皮", edited, .refuse)

        // Then
        let catalog = await service.fetchCatalog().catalog
        let stored = try await OrderServiceTestSupport.fetchOrder(
            id: "RATE-SNAPSHOT",
            from: database
        )
        #expect(stored == snapshotOrder)
        #expect(catalog.orderSourceInfos == [edited])
        #expect(
            catalog.feeItems.first { $0.name == "平台手續費" }?.defaultValue == Decimal.literal("0.06")
        )
    }

    /// 驗證空白名稱連同新的費率送出時，服務拒絕寫入，既有來源設定與訂單都保留
    ///
    /// - Throws: 資料庫讀寫失敗時丟出錯誤
    @Test
    func updateOrderSource_空白名稱連同新設定送出_拒絕且資料不變() async throws {
        // Given
        let database = BuyLedgerDatabaseTestSupport.makeInMemoryDatabase()
        let service = try await makeRateService(database: database)
        let edited = OrderSourceInfo.fixture(
            name: " \n\t ",
            fees: [FeeItemValue(feeItemName: "平台手續費", value: Decimal.literal("0.06"))]
        )

        // When
        let outcome = try await service.updateOrderSource("蝦皮", edited, .refuse)

        // Then
        let catalog = await service.fetchCatalog().catalog
        let stored = try await OrderServiceTestSupport.fetchOrder(
            id: "RATE-SNAPSHOT",
            from: database
        )
        #expect(outcome == .rejected(.emptyName))
        #expect(
            catalog.orderSourceInfos == [
                OrderSourceInfo.fixture(
                    name: "蝦皮",
                    fees: [FeeItemValue(feeItemName: "平台手續費", value: Decimal.literal("0.05"))]
                ),
            ]
        )
        #expect(stored == snapshotOrder)
    }

    /// 驗證名稱前後空白去除後仍為原名稱時，覆寫費用設定且不建立其他名稱的記錄
    ///
    /// - Throws: 資料庫讀寫失敗時丟出錯誤
    @Test
    func updateOrderSource_名稱前後含空白_去除空白並覆寫原設定() async throws {
        // Given
        let service = try await makeSeededService()
        let edited = OrderSourceInfo.fixture(
            name: " \n蝦皮\t ",
            fees: [FeeItemValue(feeItemName: "平台手續費", value: Decimal.literal("0.06"))]
        )

        // When
        _ = try await service.updateOrderSource("蝦皮", edited, .refuse)

        // Then
        let catalog = await service.fetchCatalog().catalog
        #expect(
            catalog.orderSourceInfos == [
                OrderSourceInfo.fixture(
                    name: "蝦皮",
                    fees: [FeeItemValue(feeItemName: "平台手續費", value: Decimal.literal("0.06"))]
                ),
            ]
        )
    }

    // spectra-scenario: lookup-management / Each accepted payment method carries its own value of the same fee item
    /// 驗證蝦皮接受信用卡搭配金流手續費 2%、蝦皮錢包搭配金流手續費 1% 時寫入成功，兩者各自保留自己的值
    ///
    /// - Throws: 資料庫讀寫失敗時丟出 `PersistenceError`
    @Test
    func updateOrderSource_不同付款方式各設同一費用項目_寫入成功且各自保留數值() async throws {
        // Given
        let service = try await makeSeededService()
        _ = try await service.addItem(
            .paymentMethod,
            LookupItemAddition(name: "蝦皮錢包", flags: .none)
        )
        let edited = OrderSourceInfo.fixture(
            name: "蝦皮",
            acceptedPaymentMethods: [
                AcceptedPaymentMethod(
                    paymentMethodName: "信用卡",
                    fees: [
                        FeeItemValue(feeItemName: "金流手續費", value: Decimal.literal("0.02")),
                    ]
                ),
                AcceptedPaymentMethod(
                    paymentMethodName: "蝦皮錢包",
                    fees: [
                        FeeItemValue(feeItemName: "金流手續費", value: Decimal.literal("0.01")),
                    ]
                ),
            ]
        )

        // When
        let outcome = try await service.updateOrderSource("蝦皮", edited, .refuse)

        // Then
        let readBack = await service.fetchCatalog().catalog
        let source = try #require(readBack.orderSourceInfos.first { $0.name == "蝦皮" })
        #expect(outcome == .written(readBack))
        #expect(source.acceptedPaymentMethods.map(\.paymentMethodName).sorted() == ["信用卡", "蝦皮錢包"])
        let creditCardFees = source.acceptedPaymentMethods.first { $0.paymentMethodName == "信用卡" }
        let walletFees = source.acceptedPaymentMethods.first { $0.paymentMethodName == "蝦皮錢包" }
        #expect(
            creditCardFees?.fees == [
                FeeItemValue(feeItemName: "金流手續費", value: Decimal.literal("0.02")),
            ]
        )
        #expect(
            walletFees?.fees == [
                FeeItemValue(feeItemName: "金流手續費", value: Decimal.literal("0.01")),
            ]
        )
    }

    // spectra-scenario: lookup-management / A fee item on both the order source and a payment method is refused
    /// 驗證蝦皮已有訂單來源自身的平台手續費 5% 時，再把平台手續費放進信用卡的費用會被拒絕，蝦皮維持原設定
    ///
    /// - Throws: 資料庫讀寫失敗時丟出 `PersistenceError`
    @Test
    func updateOrderSource_同一費用項目同時在來源與付款方式_被拒絕且維持原設定() async throws {
        // Given
        let service = try await makeSeededService()
        let platformValue = FeeItemValue(feeItemName: "平台手續費", value: Decimal.literal("0.05"))
        let previous = OrderSourceInfo.fixture(name: "蝦皮", fees: [platformValue])
        _ = try await service.updateOrderSource("蝦皮", previous, .refuse)
        let conflicting = OrderSourceInfo.fixture(
            name: "蝦皮",
            fees: [platformValue],
            acceptedPaymentMethods: [
                AcceptedPaymentMethod(paymentMethodName: "信用卡", fees: [platformValue]),
            ]
        )

        // When
        let outcome = try await service.updateOrderSource("蝦皮", conflicting, .refuse)

        // Then
        let readBack = await service.fetchCatalog().catalog
        #expect(
            outcome == .rejected(
                .invalidConfiguration(.feeItemOnSourceAndPaymentMethod(feeItemName: "平台手續費"))
            )
        )
        #expect(readBack.orderSourceInfos == [previous])
    }

    // spectra-scenario: lookup-management / A failed configuration write leaves the source unchanged
    /// 驗證儲存失敗時 (交易主體之後保存被拒)，丟出儲存失敗，訂單來源維持原本的名稱與設定
    ///
    /// - Throws: 暫存資料庫建立或資料讀寫失敗時丟出錯誤；未取得錯誤時由 `#require` 丟出
    @Test
    func updateOrderSource_儲存失敗_訂單來源維持原本的名稱與設定() async throws {
        // Given
        let fixture = try ResidueProbeModels.makeDiskFixture()
        defer {
            BuyLedgerDatabaseTestSupport.removeTemporaryDirectory(at: fixture.directoryURL)
        }
        let database = BuyLedgerDatabaseTestSupport.makeDatabase(with: fixture)
        let seedService = try await makeSeededService(database: database)
        let platformValue = FeeItemValue(feeItemName: "平台手續費", value: Decimal.literal("0.05"))
        let previous = OrderSourceInfo.fixture(name: "蝦皮", fees: [platformValue])
        _ = try await seedService.updateOrderSource("蝦皮", previous, .refuse)
        let mockDatabase = MockBuyLedgerDatabase(database: database)
        mockDatabase.mode = .saveFailureAfterBody
        let failingService = LookupServiceTestSupport.makeService(database: mockDatabase)
        let edited = OrderSourceInfo.fixture(
            name: "蝦皮",
            fees: [
                FeeItemValue(feeItemName: "平台手續費", value: Decimal.literal("0.08")),
            ]
        )
        var actualError: PersistenceError?

        // When
        do {
            _ = try await failingService.updateOrderSource("蝦皮", edited, .refuse)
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
        #expect(readBack.orderSourceInfos == [previous])
    }

    /// 驗證設定違反不變式或引用不存在的主檔時，回傳對應的違規原因，蝦皮維持原本沒有設定的狀態
    ///
    /// - Parameter example: 違反不變式的訂單來源設定與預期的違規原因
    /// - Throws: 資料庫讀寫失敗時丟出 `PersistenceError`
    @Test(arguments: LookupServiceOrderSourceConfigurationTests.rejectedConfigurationExamples)
    func updateOrderSource_設定不合法_回傳違規原因且維持原設定(example: RejectedConfigurationExample) async throws {
        // Given
        let service = try await makeSeededService()

        // When
        let outcome = try await service.updateOrderSource("蝦皮", example.edited, .refuse)

        // Then
        let readBack = await service.fetchCatalog().catalog
        #expect(outcome == .rejected(.invalidConfiguration(example.expectedViolation)))
        #expect(readBack.orderSourceInfos == [OrderSourceInfo.fixture(name: "蝦皮")])
    }

    /// 驗證選擇器新增主檔沒有的付款方式時，主檔新建該付款方式且旗標照傳入，同時加進訂單來源的接受清單
    ///
    /// - Throws: 資料庫讀寫失敗時丟出 `PersistenceError`
    @Test
    func addAcceptedPaymentMethod_付款方式主檔沒有_新建主檔旗標照傳入並加入接受清單() async throws {
        // Given
        let service = try await makeSeededService()
        let flags = PaymentMethodFlags(
            isCardless: true,
            isBankTransfer: false,
            isCashOnDelivery: false
        )

        // When
        let catalog = try await service.addAcceptedPaymentMethod(
            "蝦皮",
            LookupItemAddition(name: "行動支付", flags: flags)
        )

        // Then
        let readBack = await service.fetchCatalog().catalog
        #expect(catalog == readBack)
        #expect(
            catalog.paymentMethods.first { $0.name == "行動支付" }
                == PaymentMethodInfo(name: "行動支付", flags: flags)
        )
        #expect(
            catalog.orderSourceInfos == [
                OrderSourceInfo(
                    name: "蝦皮",
                    fees: [],
                    acceptedPaymentMethods: [
                        AcceptedPaymentMethod(paymentMethodName: "行動支付", fees: []),
                    ]
                ),
            ]
        )
    }

    /// 驗證付款方式名稱已存在於主檔時，只加進接受清單，既有旗標不被傳入的旗標改寫
    ///
    /// - Throws: 資料庫讀寫失敗時丟出 `PersistenceError`
    @Test
    func addAcceptedPaymentMethod_付款方式主檔已有同名_旗標不變且加入接受清單() async throws {
        // Given
        let service = try await makeSeededService()
        let existingFlags = PaymentMethodFlags(
            isCardless: false,
            isBankTransfer: true,
            isCashOnDelivery: false
        )
        _ = try await service.addItem(
            .paymentMethod,
            LookupItemAddition(name: "匯款", flags: existingFlags)
        )

        // When
        let catalog = try await service.addAcceptedPaymentMethod(
            "蝦皮",
            LookupItemAddition(name: "匯款", flags: .none)
        )

        // Then
        #expect(
            catalog.paymentMethods.first { $0.name == "匯款" }
                == PaymentMethodInfo(name: "匯款", flags: existingFlags)
        )
        #expect(
            catalog.orderSourceInfos.first { $0.name == "蝦皮" }?.acceptedPaymentMethods
                == [AcceptedPaymentMethod(paymentMethodName: "匯款", fees: [])]
        )
    }

    /// 驗證訂單的訂單來源已從主檔刪除時，新增付款方式會重建該訂單來源的記錄並接受該付款方式
    ///
    /// - Throws: 資料庫讀寫失敗時丟出 `PersistenceError`
    @Test
    func addAcceptedPaymentMethod_訂單來源記錄已刪除_重建記錄並接受該付款方式() async throws {
        // Given
        let service = LookupServiceTestSupport.makeService(
            database: BuyLedgerDatabaseTestSupport.makeInMemoryDatabase()
        )

        // When
        let catalog = try await service.addAcceptedPaymentMethod(
            "蝦皮",
            LookupItemAddition(name: "行動支付", flags: .none)
        )

        // Then
        let readBack = await service.fetchCatalog().catalog
        #expect(catalog == readBack)
        #expect(
            catalog.orderSourceInfos == [
                OrderSourceInfo(
                    name: "蝦皮",
                    fees: [],
                    acceptedPaymentMethods: [
                        AcceptedPaymentMethod(paymentMethodName: "行動支付", fees: []),
                    ]
                ),
            ]
        )
        #expect(catalog.paymentMethods == [PaymentMethodInfo(name: "行動支付", flags: .none)])
    }

    /// 驗證資料庫有兩筆同名訂單來源記錄時，新增付款方式會加進每一筆的接受清單，費用為空
    ///
    /// - Throws: 資料庫讀寫失敗時丟出 `PersistenceError`
    @Test
    func addAcceptedPaymentMethod_有兩筆同名記錄_兩筆都加入接受清單且費用為空() async throws {
        // Given
        let database = BuyLedgerDatabaseTestSupport.makeInMemoryDatabase()
        let service = try await makeSeededService(database: database)
        try await database.write { context throws(PersistenceError) in
            context.insert(OrderSourceRecord(name: "蝦皮"))
        }

        // When
        let catalog = try await service.addAcceptedPaymentMethod(
            "蝦皮",
            LookupItemAddition(name: "銀行轉帳", flags: .none)
        )

        // Then
        let readBack = await service.fetchCatalog().catalog
        let accepting = OrderSourceInfo(
            name: "蝦皮",
            fees: [],
            acceptedPaymentMethods: [
                AcceptedPaymentMethod(paymentMethodName: "銀行轉帳", fees: []),
            ]
        )
        #expect(catalog == readBack)
        #expect(readBack.orderSourceInfos == [accepting, accepting])
    }

    /// 驗證兩筆同名訂單來源記錄中有一筆已接受該付款方式時，已接受的那筆不重複加入且費用保留，另一筆補上
    ///
    /// - Throws: 資料庫讀寫失敗時丟出 `PersistenceError`
    @Test
    func addAcceptedPaymentMethod_兩筆同名記錄其中一筆已接受_不重複加入且另一筆補上() async throws {
        // Given
        let database = BuyLedgerDatabaseTestSupport.makeInMemoryDatabase()
        let service = LookupServiceTestSupport.makeService(database: database)
        try await database.write { context throws(PersistenceError) in
            let accepted = OrderSourceRecord(name: "蝦皮")
            accepted.acceptedPaymentMethods = [
                PersistedAcceptedPaymentMethod(
                    paymentMethodName: "銀行轉帳",
                    fees: [
                        PersistedFeeItemValue(feeItemName: "金流手續費", value: Decimal.literal("0.02")),
                    ]
                ),
            ]
            context.insert(accepted)
            context.insert(OrderSourceRecord(name: "蝦皮"))
        }

        // When
        let catalog = try await service.addAcceptedPaymentMethod(
            "蝦皮",
            LookupItemAddition(name: "銀行轉帳", flags: .none)
        )

        // Then
        let readBack = await service.fetchCatalog().catalog
        let alreadyAccepting = OrderSourceInfo(
            name: "蝦皮",
            fees: [],
            acceptedPaymentMethods: [
                AcceptedPaymentMethod(
                    paymentMethodName: "銀行轉帳",
                    fees: [LookupServiceTestSupport.feeValue("金流手續費", "0.02")]
                ),
            ]
        )
        let newlyAccepting = OrderSourceInfo(
            name: "蝦皮",
            fees: [],
            acceptedPaymentMethods: [
                AcceptedPaymentMethod(paymentMethodName: "銀行轉帳", fees: []),
            ]
        )
        // 兩筆同名記錄的讀取順序不固定，回傳目錄與讀回目錄各自以內容比對
        #expect(catalog.orderSourceInfos.count == 2)
        #expect(catalog.orderSourceInfos.contains(alreadyAccepting))
        #expect(catalog.orderSourceInfos.contains(newlyAccepting))
        #expect(readBack.orderSourceInfos.count == 2)
        #expect(readBack.orderSourceInfos.contains(alreadyAccepting))
        #expect(readBack.orderSourceInfos.contains(newlyAccepting))
    }
}

// MARK: - Nested Types

extension LookupServiceOrderSourceConfigurationTests {

    /// 一筆違反設定不變式的測試資料
    struct RejectedConfigurationExample: Sendable {

        /// 要寫入的訂單來源與設定，名稱是已存在的蝦皮
        let edited: OrderSourceInfo

        /// 預期的違規原因
        let expectedViolation: OrderSourceConfigurationViolation
    }
}

// MARK: - Private Method

private extension LookupServiceOrderSourceConfigurationTests {

    /// 在指定資料庫預先寫入蝦皮、信用卡與三個費用項目，建立主檔 Service
    ///
    /// - Parameter database: 要寫入的資料庫，預設為獨立的記憶體資料庫
    /// - Returns: 已寫入主檔的正式主檔 Service
    /// - Throws: 資料庫寫入失敗時丟出 `PersistenceError`
    func makeSeededService(
        database: any BuyLedgerDatabaseProtocol = BuyLedgerDatabaseTestSupport
            .makeInMemoryDatabase()
    ) async throws -> LookupService {
        let platformFee = FeeItemInfo.fixture(
            name: "平台手續費",
            calculation: .rate,
            rateBase: .chargedAmount,
            rounding: .roundUp
        )
        let paymentFee = FeeItemInfo.fixture(
            name: "金流手續費",
            calculation: .rate,
            rateBase: .chargedAmount,
            rounding: .unrounded
        )
        let packagingFee = FeeItemInfo.fixture(name: "包材費", calculation: .fixedAmount)
        let service = LookupServiceTestSupport.makeService(database: database)
        _ = try await service.addItem(.orderSource, LookupItemAddition(name: "蝦皮", flags: .none))
        _ = try await service.addItem(.paymentMethod, LookupItemAddition(name: "信用卡", flags: .none))
        _ = try await service.addFeeItem(platformFee)
        _ = try await service.addFeeItem(paymentFee)
        _ = try await service.addFeeItem(packagingFee)
        return service
    }

    /// 建立含 5% 主檔預設值、蝦皮設定與既有訂單快照的測試服務
    ///
    /// - Parameter database: 要寫入的獨立測試資料庫
    /// - Returns: 已準備主檔、設定與訂單的服務
    /// - Throws: 資料庫讀寫失敗時丟出錯誤
    func makeRateService(database: BuyLedgerDatabase) async throws -> LookupService {
        let service = try await makeSeededService(database: database)
        _ = try await service.updateFeeItem(
            "平台手續費",
            FeeItemInfo.fixture(
                name: "平台手續費",
                calculation: .rate,
                rateBase: .chargedAmount,
                rounding: .roundUp,
                defaultValue: Decimal.literal("0.05")
            ),
            .refuse
        )
        _ = try await service.updateOrderSource(
            "蝦皮",
            OrderSourceInfo.fixture(
                name: "蝦皮",
                fees: [FeeItemValue(feeItemName: "平台手續費", value: Decimal.literal("0.05"))]
            ),
            .refuse
        )
        try await OrderServiceTestSupport.seed([snapshotOrder], database: database)
        return service
    }
}
