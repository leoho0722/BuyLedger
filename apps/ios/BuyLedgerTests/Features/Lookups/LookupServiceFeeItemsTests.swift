//
//  LookupServiceFeeItemsTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/11/18.
//

import Foundation
import Testing

@testable import BuyLedger

/// `LookupService` 的單元測試，涵蓋費用項目的新增、刪除與名稱不變的更新，以及被訂單來源設定引用時鎖住計算方式
struct LookupServiceFeeItemsTests {

    // MARK: - Properties

    /// 值不合法而被拒絕的三種費用項目，各自對應一個違規原因
    private static let invalidFeeItemExamples: [InvalidFeeItemExample] = [
        InvalidFeeItemExample(
            feeItem: FeeItemInfo.fixture(name: "  ", calculation: .fixedAmount, defaultValue: 30),
            expectedViolation: .emptyName
        ),
        InvalidFeeItemExample(
            feeItem: FeeItemInfo.fixture(
                name: "刷卡手續費",
                calculation: .rate,
                defaultValue: Decimal.literal("1.2")
            ),
            expectedViolation: .rateOutOfRange
        ),
        InvalidFeeItemExample(
            feeItem: FeeItemInfo.fixture(name: "包材費", calculation: .fixedAmount, defaultValue: -1),
            expectedViolation: .negativeFixedAmount
        ),
    ]

    /// 名稱不變時可以改的三種設定，編輯後的費用項目都以平台手續費為底
    private static let unchangedNameEditExamples: [UnchangedNameEditExample] = [
        UnchangedNameEditExample(
            edited: FeeItemInfo.fixture(
                name: "平台手續費",
                calculation: .rate,
                rateBase: .chargedAmount,
                rounding: .roundUp,
                defaultValue: Decimal.literal("0.06"),
                appliesToNewOrders: false
            )
        ),
        UnchangedNameEditExample(
            edited: FeeItemInfo.fixture(
                name: "平台手續費",
                calculation: .rate,
                rateBase: .chargedAmount,
                rounding: .unrounded,
                defaultValue: Decimal.literal("0.05"),
                appliesToNewOrders: false
            )
        ),
        UnchangedNameEditExample(
            edited: FeeItemInfo.fixture(
                name: "平台手續費",
                calculation: .rate,
                rateBase: .chargedAmount,
                rounding: .roundUp,
                defaultValue: Decimal.literal("0.05"),
                appliesToNewOrders: true
            )
        ),
    ]

    /// 平台手續費：比例、收款、無條件進位、不自動帶入，作為更新與引用情境的既有項目
    private let platformFee = FeeItemInfo.fixture(
        name: "平台手續費",
        calculation: .rate,
        rateBase: .chargedAmount,
        rounding: .roundUp,
        defaultValue: Decimal.literal("0.05"),
        appliesToNewOrders: false
    )

    // spectra-scenario: lookup-management / Add a fee item
    // spectra-scenario: order-fee-items / A fixed amount item
    /// 驗證新增固定金額 30 且自動帶入新訂單的包材費後，清單含該項目，計算方式與預設值照存
    ///
    /// - Throws: 資料庫讀寫失敗時丟出 `PersistenceError`
    @Test
    func addFeeItem_新增固定金額包材費_清單含固定金額三十且自動帶入新訂單() async throws {
        // Given
        let service = LookupServiceTestSupport.makeService(
            database: BuyLedgerDatabaseTestSupport.makeInMemoryDatabase()
        )
        let feeItem = FeeItemInfo.fixture(
            name: "包材費",
            calculation: .fixedAmount,
            rateBase: .chargedAmount,
            rounding: .unrounded,
            defaultValue: 30,
            appliesToNewOrders: true
        )

        // When
        let outcome = try await service.addFeeItem(feeItem)

        // Then
        let readBack = await service.fetchCatalog().catalog
        #expect(outcome == .written(FeeItemWriteResult(catalog: readBack, affectedOrders: [])))
        #expect(
            readBack.feeItems == [
                FeeItemInfo(
                    name: "包材費",
                    calculation: .fixedAmount,
                    rateBase: .chargedAmount,
                    rounding: .unrounded,
                    defaultValue: 30,
                    appliesToNewOrders: true
                ),
            ]
        )
    }

    /// 驗證新增名稱前後含空白與換行的費用項目後，名稱被修剪且其餘欄位保持不變
    ///
    /// - Throws: 資料庫讀寫失敗時丟出 `PersistenceError`
    @Test
    func addFeeItem_名稱含前後空白與換行_修剪名稱且其他欄位不變() async throws {
        // Given
        let service = LookupServiceTestSupport.makeService(
            database: BuyLedgerDatabaseTestSupport.makeInMemoryDatabase()
        )
        let feeItem = FeeItemInfo.fixture(
            name: " \n包材費\t ",
            calculation: .fixedAmount,
            rounding: .roundUp,
            defaultValue: 30,
            appliesToNewOrders: true
        )

        // When
        let outcome = try await service.addFeeItem(feeItem)

        // Then
        let readBack = await service.fetchCatalog().catalog
        #expect(outcome == .written(FeeItemWriteResult(catalog: readBack, affectedOrders: [])))
        #expect(
            readBack.feeItems == [
                FeeItemInfo(
                    name: "包材費",
                    calculation: .fixedAmount,
                    rateBase: .chargedAmount,
                    rounding: .roundUp,
                    defaultValue: 30,
                    appliesToNewOrders: true
                ),
            ]
        )
    }

    // spectra-scenario: order-fee-items / A rate item with the foreign card payment base
    /// 驗證新增以國外刷卡支付金額為基準、不處理尾數、自動帶入的 1.5% 刷卡手續費後，各欄位照存
    ///
    /// - Throws: 資料庫讀寫失敗時丟出 `PersistenceError`
    @Test
    func addFeeItem_新增國外刷卡基準的比例費用_存入比例基準尾數與自動帶入() async throws {
        // Given
        let service = LookupServiceTestSupport.makeService(
            database: BuyLedgerDatabaseTestSupport.makeInMemoryDatabase()
        )
        let feeItem = FeeItemInfo.fixture(
            name: "刷卡手續費",
            calculation: .rate,
            rateBase: .foreignCardPayment,
            rounding: .unrounded,
            defaultValue: Decimal.literal("0.015"),
            appliesToNewOrders: true
        )

        // When
        _ = try await service.addFeeItem(feeItem)

        // Then
        let readBack = await service.fetchCatalog().catalog
        #expect(
            readBack.feeItems == [
                FeeItemInfo(
                    name: "刷卡手續費",
                    calculation: .rate,
                    rateBase: .foreignCardPayment,
                    rounding: .unrounded,
                    defaultValue: Decimal.literal("0.015"),
                    appliesToNewOrders: true
                ),
            ]
        )
    }

    /// 驗證新增的名稱已被其他費用項目使用時，回傳名稱已存在，既有項目維持原值
    ///
    /// - Throws: 資料庫讀寫失敗時丟出 `PersistenceError`
    @Test
    func addFeeItem_名稱已被使用_回傳名稱已存在且既有項目不變() async throws {
        // Given
        let service = LookupServiceTestSupport.makeService(
            database: BuyLedgerDatabaseTestSupport.makeInMemoryDatabase()
        )
        let existing = FeeItemInfo.fixture(name: "包材費", calculation: .fixedAmount, defaultValue: 30)
        _ = try await service.addFeeItem(existing)
        let duplicate = FeeItemInfo.fixture(
            name: "包材費",
            calculation: .fixedAmount,
            defaultValue: 50
        )

        // When
        let outcome = try await service.addFeeItem(duplicate)

        // Then
        let readBack = await service.fetchCatalog().catalog
        #expect(outcome == .rejected(.nameAlreadyUsed))
        #expect(readBack.feeItems == [existing])
    }

    /// 驗證新增的費用項目值不合法時，回傳對應的違規原因且不寫入
    ///
    /// - Parameter example: 不合法的費用項目與預期的違規原因
    /// - Throws: 資料庫讀寫失敗時丟出 `PersistenceError`
    @Test(arguments: LookupServiceFeeItemsTests.invalidFeeItemExamples)
    func addFeeItem_值不合法_回傳違規原因且不寫入(example: InvalidFeeItemExample) async throws {
        // Given
        let service = LookupServiceTestSupport.makeService(
            database: BuyLedgerDatabaseTestSupport.makeInMemoryDatabase()
        )

        // When
        let outcome = try await service.addFeeItem(example.feeItem)

        // Then
        let readBack = await service.fetchCatalog().catalog
        #expect(outcome == .rejected(.invalidValue(example.expectedViolation)))
        #expect(readBack.feeItems.isEmpty)
    }

    /// 驗證刪除費用項目後，回傳不含該項目的完整目錄，並等於寫入後另一次讀取的目錄
    ///
    /// - Throws: 資料庫讀寫失敗時丟出 `PersistenceError`
    @Test
    func removeFeeItem_刪除費用項目_回傳完整目錄且等於另一次讀取() async throws {
        // Given
        let service = LookupServiceTestSupport.makeService(
            database: BuyLedgerDatabaseTestSupport.makeInMemoryDatabase()
        )
        let kept = FeeItemInfo.fixture(name: "包材費", calculation: .fixedAmount, defaultValue: 30)
        _ = try await service.addFeeItem(kept)
        _ = try await service.addFeeItem(platformFee)

        // When
        let catalog = try await service.removeFeeItem("平台手續費")

        // Then
        let readBack = await service.fetchCatalog().catalog
        #expect(catalog.feeItems == [kept])
        #expect(catalog == readBack)
    }

    /// 驗證名稱不變時，修改預設值、尾數處理或自動帶入設定都能寫入，並讀回編輯後的設定
    ///
    /// - Parameter example: 編輯後的費用項目，名稱與編輯前相同
    /// - Throws: 資料庫讀寫失敗時丟出 `PersistenceError`
    @Test(arguments: LookupServiceFeeItemsTests.unchangedNameEditExamples)
    func updateFeeItem_名稱不變_寫入編輯後的設定(example: UnchangedNameEditExample) async throws {
        // Given
        let service = LookupServiceTestSupport.makeService(
            database: BuyLedgerDatabaseTestSupport.makeInMemoryDatabase()
        )
        _ = try await service.addFeeItem(platformFee)

        // When
        let outcome = try await service.updateFeeItem("平台手續費", example.edited, .refuse)

        // Then
        let readBack = await service.fetchCatalog().catalog
        #expect(outcome == .written(FeeItemWriteResult(catalog: readBack, affectedOrders: [])))
        #expect(readBack.feeItems == [example.edited])
    }

    // spectra-scenario: lookup-management / A referenced fee item keeps its calculation
    /// 驗證蝦皮設定了平台手續費 5% 後，把平台手續費由比例改成固定金額被拒絕，回傳引用它的蝦皮，費用項目維持比例
    ///
    /// - Throws: 資料庫讀寫失敗時丟出 `PersistenceError`
    @Test
    func updateFeeItem_被訂單來源引用時改算法_拒絕並回傳引用的訂單來源且主檔不變() async throws {
        // Given
        let service = LookupServiceTestSupport.makeService(
            database: BuyLedgerDatabaseTestSupport.makeInMemoryDatabase()
        )
        _ = try await service.addItem(.orderSource, LookupItemAddition(name: "蝦皮", flags: .none))
        _ = try await service.addFeeItem(platformFee)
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
        let toFixedAmount = FeeItemInfo.fixture(
            name: "平台手續費",
            calculation: .fixedAmount,
            rateBase: .chargedAmount,
            rounding: .roundUp,
            defaultValue: 30,
            appliesToNewOrders: false
        )

        // When
        let outcome = try await service.updateFeeItem("平台手續費", toFixedAmount, .refuse)

        // Then
        let readBack = await service.fetchCatalog().catalog
        #expect(outcome == .rejected(.calculationLocked(referencingOrderSources: ["蝦皮"])))
        #expect(readBack.feeItems == [platformFee])
    }

    /// 驗證多個訂單來源引用同一個費用項目時 (一個用自身費用、一個用接受的付款方式)，拒絕結果依名稱排序列出
    ///
    /// - Throws: 資料庫讀寫失敗時丟出 `PersistenceError`
    @Test
    func updateFeeItem_多個訂單來源引用_依名稱排序列出全部引用者() async throws {
        // Given
        let service = LookupServiceTestSupport.makeService(
            database: BuyLedgerDatabaseTestSupport.makeInMemoryDatabase()
        )
        _ = try await service.addItem(.orderSource, LookupItemAddition(name: "蝦皮", flags: .none))
        _ = try await service.addItem(.orderSource, LookupItemAddition(name: "IG", flags: .none))
        _ = try await service.addItem(.paymentMethod, LookupItemAddition(name: "信用卡", flags: .none))
        _ = try await service.addFeeItem(platformFee)
        let value = FeeItemValue(feeItemName: "平台手續費", value: Decimal.literal("0.05"))
        _ = try await service.updateOrderSource(
            "蝦皮",
            OrderSourceInfo.fixture(name: "蝦皮", fees: [value]),
            .refuse
        )
        _ = try await service.updateOrderSource(
            "IG",
            OrderSourceInfo.fixture(
                name: "IG",
                acceptedPaymentMethods: [
                    AcceptedPaymentMethod(paymentMethodName: "信用卡", fees: [value]),
                ]
            ),
            .refuse
        )
        let toFixedAmount = FeeItemInfo.fixture(
            name: "平台手續費",
            calculation: .fixedAmount,
            defaultValue: 30
        )

        // When
        let outcome = try await service.updateFeeItem("平台手續費", toFixedAmount, .refuse)

        // Then
        // zh-Hant 的排序規則把漢字排在拉丁字母前
        #expect(outcome == .rejected(.calculationLocked(referencingOrderSources: ["蝦皮", "IG"])))
    }

    /// 驗證費用項目沒有被任何訂單來源引用時，可以把計算方式由比例改成固定金額
    ///
    /// - Throws: 資料庫讀寫失敗時丟出 `PersistenceError`
    @Test
    func updateFeeItem_未被引用時改算法_寫入新的計算方式() async throws {
        // Given
        let service = LookupServiceTestSupport.makeService(
            database: BuyLedgerDatabaseTestSupport.makeInMemoryDatabase()
        )
        _ = try await service.addFeeItem(platformFee)
        let toFixedAmount = FeeItemInfo.fixture(
            name: "平台手續費",
            calculation: .fixedAmount,
            rateBase: .chargedAmount,
            rounding: .roundUp,
            defaultValue: 30,
            appliesToNewOrders: false
        )

        // When
        let outcome = try await service.updateFeeItem("平台手續費", toFixedAmount, .refuse)

        // Then
        let readBack = await service.fetchCatalog().catalog
        #expect(outcome == .written(FeeItemWriteResult(catalog: readBack, affectedOrders: [])))
        #expect(readBack.feeItems == [toFixedAmount])
    }

    /// 驗證編輯後的費用項目值不合法時，回傳違規原因，既有設定維持原值
    ///
    /// - Throws: 資料庫讀寫失敗時丟出 `PersistenceError`
    @Test
    func updateFeeItem_編輯後的值不合法_回傳違規原因且主檔不變() async throws {
        // Given
        let service = LookupServiceTestSupport.makeService(
            database: BuyLedgerDatabaseTestSupport.makeInMemoryDatabase()
        )
        _ = try await service.addFeeItem(platformFee)
        let invalid = FeeItemInfo.fixture(
            name: "平台手續費",
            calculation: .rate,
            rateBase: .chargedAmount,
            rounding: .roundUp,
            defaultValue: Decimal.literal("1.2")
        )

        // When
        let outcome = try await service.updateFeeItem("平台手續費", invalid, .refuse)

        // Then
        let readBack = await service.fetchCatalog().catalog
        #expect(outcome == .rejected(.invalidValue(.rateOutOfRange)))
        #expect(readBack.feeItems == [platformFee])
    }

    /// 驗證讀出的費用項目依名稱自然排序，與寫入順序無關
    ///
    /// - Throws: 資料庫讀寫失敗時丟出 `PersistenceError`
    @Test
    func fetchCatalog_費用項目寫入順序不同_依名稱自然排序() async throws {
        // Given
        let service = LookupServiceTestSupport.makeService(
            database: BuyLedgerDatabaseTestSupport.makeInMemoryDatabase()
        )
        _ = try await service.addFeeItem(FeeItemInfo.fixture(name: "運費", calculation: .fixedAmount))
        _ = try await service.addFeeItem(
            FeeItemInfo.fixture(name: "包材費", calculation: .fixedAmount)
        )
        _ = try await service.addFeeItem(FeeItemInfo.fixture(name: "金流手續費"))

        // When
        let feeItems = await service.fetchCatalog().catalog.feeItems

        // Then
        #expect(feeItems.map(\.name) == ["包材費", "金流手續費", "運費"])
    }
}

// MARK: - Nested Types

extension LookupServiceFeeItemsTests {

    /// 一筆值不合法的費用項目測試資料
    struct InvalidFeeItemExample: Sendable {

        /// 要新增的費用項目
        let feeItem: FeeItemInfo

        /// 預期的違規原因
        let expectedViolation: FeeItemViolation
    }

    /// 一筆名稱不變的編輯測試資料
    struct UnchangedNameEditExample: Sendable {

        /// 編輯後的費用項目，名稱與編輯前相同
        let edited: FeeItemInfo
    }
}
