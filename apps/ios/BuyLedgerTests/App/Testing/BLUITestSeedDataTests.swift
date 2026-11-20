//
//  BLUITestSeedDataTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/10/17.
//

import Foundation
import SwiftData
import Testing

@testable import BuyLedger

#if DEBUG

/// `BLUITestSeedData` 的單元測試，確認種子寫入的主檔與訂單欄位不是本地化 key
struct BLUITestSeedDataTests {

    // MARK: - Properties

    /// 會寫入主檔的種子組合，也就是除了 `empty` 以外的全部組合
    private static let populatedProfiles = BLUITestSeedProfile.allCases.filter {
        $0 != .empty
    }

    // spectra-scenario: ui-test-launch-harness / Seeded master data names are user data
    /// 驗證每個種子組合寫入的主檔名稱、訂單來源設定與訂單引用的主檔欄位，都不符合本地化 key 的格式
    ///
    /// - Parameter profile: 要寫入的種子組合
    /// - Throws: 寫入或讀回 store 失敗時重新丟出 SwiftData 的錯誤
    @Test(arguments: BLUITestSeedProfile.allCases)
    func seed_各種子組合_主檔與訂單欄位不含本地化Key(profile: BLUITestSeedProfile) throws {
        // Given
        let container = TestContainerCreationLock.withLock {
            PersistenceContainer.makeInMemory(for: .testing)
        }
        let localizationKeyPattern = "^[a-z]+(\\.[a-z][a-zA-Z0-9]*){2,3}$"
        let seedContext = ModelContext(container)
        let seedData = BLUITestSeedData(context: seedContext)

        // When
        seedData.seed(profile, referenceDate: TestDependencies.fixedNow)
        try seedContext.save()

        // Then
        let violations = try seededValues(in: ModelContext(container))
            .filter {
                $0.value.range(of: localizationKeyPattern, options: .regularExpression) != nil
            }
            .map {
                "\($0.field)：\($0.value)"
            }
        #expect(violations.isEmpty, "種子組合 \(profile.rawValue) 含本地化 key 形狀的資料值：\(violations)")
    }

    // spectra-scenario: ui-test-launch-harness / Seeded master data names are user data / payment method names seeded with master data
    /// 驗證 `lookupsOnly` 種子的付款方式名稱與三個旗標，與規格範例表完全相同
    ///
    /// - Throws: 寫入或讀回 store 失敗時重新丟出 SwiftData 的錯誤
    @Test
    func seed_主檔種子組合_付款方式名稱與旗標符合規格範例() throws {
        // Given
        let container = TestContainerCreationLock.withLock {
            PersistenceContainer.makeInMemory(for: .testing)
        }
        let expected: [String: PaymentMethodFlags] = [
            "信用卡": PaymentMethodFlags(
                isCardless: false,
                isBankTransfer: false,
                isCashOnDelivery: false
            ),
            "銀行轉帳": PaymentMethodFlags(
                isCardless: false,
                isBankTransfer: true,
                isCashOnDelivery: false
            ),
            "無卡": PaymentMethodFlags(
                isCardless: true,
                isBankTransfer: false,
                isCashOnDelivery: false
            ),
            "貨到付款": PaymentMethodFlags(
                isCardless: false,
                isBankTransfer: false,
                isCashOnDelivery: true
            ),
            "LINE Pay": PaymentMethodFlags(
                isCardless: false,
                isBankTransfer: false,
                isCashOnDelivery: false
            ),
            "Apple Pay": PaymentMethodFlags(
                isCardless: false,
                isBankTransfer: false,
                isCashOnDelivery: false
            ),
        ]
        let seedContext = ModelContext(container)
        let seedData = BLUITestSeedData(context: seedContext)

        // When
        seedData.seed(.lookupsOnly, referenceDate: TestDependencies.fixedNow)
        try seedContext.save()

        // Then
        let records = try ModelContext(container).fetch(FetchDescriptor<PaymentMethodRecord>())
        let actual = Dictionary(
            uniqueKeysWithValues: records.map {
                (
                    $0.name,
                    PaymentMethodFlags(
                        isCardless: $0.isCardless,
                        isBankTransfer: $0.isBankTransfer,
                        isCashOnDelivery: $0.isCashOnDelivery
                    )
                )
            }
        )
        #expect(actual == expected)
    }

    // spectra-scenario: ui-test-launch-harness / Populated profile seeds fee configuration
    /// 驗證每個寫入主檔的種子組合都有自動帶入新訂單的費用項目，以及自身有費用且接受帶費用付款方式的訂單來源
    ///
    /// - Parameter profile: 要寫入的種子組合
    /// - Throws: 寫入或讀回 store 失敗時重新丟出 SwiftData 的錯誤
    @Test(arguments: BLUITestSeedDataTests.populatedProfiles)
    func seed_寫入主檔的種子組合_有自動帶入的費用項目與帶費用的訂單來源(profile: BLUITestSeedProfile) throws {
        // Given
        let container = TestContainerCreationLock.withLock {
            PersistenceContainer.makeInMemory(for: .testing)
        }
        let seedContext = ModelContext(container)
        let seedData = BLUITestSeedData(context: seedContext)

        // When
        seedData.seed(profile, referenceDate: TestDependencies.fixedNow)
        try seedContext.save()

        // Then
        let context = ModelContext(container)
        let feeItems = try context.fetch(FetchDescriptor<FeeItemRecord>())
        let orderSources = try context.fetch(FetchDescriptor<OrderSourceRecord>())
        let hasFeeOnSourceAndOnPaymentMethod = orderSources.contains {
            !$0.fees.isEmpty
                && $0.acceptedPaymentMethods.contains {
                    !$0.fees.isEmpty
                }
        }
        #expect(
            feeItems.contains { $0.appliesToNewOrders },
            "種子組合 \(profile.rawValue) 沒有自動帶入新訂單的費用項目"
        )
        #expect(hasFeeOnSourceAndOnPaymentMethod, "種子組合 \(profile.rawValue) 沒有同時有自身費用與帶費用付款方式的訂單來源")
    }

    /// 驗證每個種子組合的訂單來源設定，接受的付款方式與費用項目名稱都存在於各自的主檔
    ///
    /// - Parameter profile: 要寫入的種子組合
    /// - Throws: 寫入或讀回 store 失敗時重新丟出 SwiftData 的錯誤
    @Test(arguments: BLUITestSeedProfile.allCases)
    func seed_各種子組合_訂單來源設定引用的名稱都存在於主檔(profile: BLUITestSeedProfile) throws {
        // Given
        let container = TestContainerCreationLock.withLock {
            PersistenceContainer.makeInMemory(for: .testing)
        }
        let seedContext = ModelContext(container)
        let seedData = BLUITestSeedData(context: seedContext)

        // When
        seedData.seed(profile, referenceDate: TestDependencies.fixedNow)
        try seedContext.save()

        // Then
        let context = ModelContext(container)
        let paymentMethodNames = Set(
            try context.fetch(FetchDescriptor<PaymentMethodRecord>()).map(\.name)
        )
        let feeItemNames = Set(try context.fetch(FetchDescriptor<FeeItemRecord>()).map(\.name))
        var unknownReferences: [String] = []
        for source in try context.fetch(FetchDescriptor<OrderSourceRecord>()) {
            let feeNames = source.fees.map(\.feeItemName)
                + source.acceptedPaymentMethods.flatMap { $0.fees.map(\.feeItemName) }
            unknownReferences += feeNames.filter { !feeItemNames.contains($0) }
            unknownReferences += source.acceptedPaymentMethods.map(\.paymentMethodName)
                .filter { !paymentMethodNames.contains($0) }
        }
        #expect(
            unknownReferences.isEmpty,
            "種子組合 \(profile.rawValue) 的訂單來源設定引用了主檔沒有的名稱：\(unknownReferences)"
        )
    }

    // spectra-scenario: ui-test-launch-harness / Populated profile seeds fee configuration
    /// 驗證 `lookupsOnly` 種子的費用項目與訂單來源設定，符合測試明列的欄位值
    ///
    /// - Throws: 寫入或讀回 store 失敗時重新丟出 SwiftData 的錯誤
    @Test
    func seed_主檔種子組合_費用項目與訂單來源設定符合測試預期() throws {
        // Given
        let container = TestContainerCreationLock.withLock {
            PersistenceContainer.makeInMemory(for: .testing)
        }
        let expectedFeeItems: [String: SeededFeeItem] = [
            "刷卡手續費": SeededFeeItem(
                calculation: "rate",
                rateBase: "foreignCardPayment",
                rounding: "unrounded",
                defaultValue: Decimal.literal("0.015"),
                appliesToNewOrders: true
            ),
            "平台手續費": SeededFeeItem(
                calculation: "rate",
                rateBase: "chargedAmount",
                rounding: "roundUp",
                defaultValue: Decimal.literal("0"),
                appliesToNewOrders: false
            ),
            "金流手續費": SeededFeeItem(
                calculation: "rate",
                rateBase: "chargedAmount",
                rounding: "unrounded",
                defaultValue: Decimal.literal("0"),
                appliesToNewOrders: false
            ),
            "包材費": SeededFeeItem(
                calculation: "fixedAmount",
                rateBase: "chargedAmount",
                rounding: "unrounded",
                defaultValue: Decimal.literal("30"),
                appliesToNewOrders: false
            ),
        ]
        let expectedOrderSources: [String: SeededOrderSource] = [
            "蝦皮": SeededOrderSource(
                fees: [
                    PersistedFeeItemValue(feeItemName: "平台手續費", value: Decimal.literal("0.05")),
                ],
                acceptedPaymentMethods: [
                    PersistedAcceptedPaymentMethod(
                        paymentMethodName: "信用卡",
                        fees: [
                            PersistedFeeItemValue(
                                feeItemName: "金流手續費",
                                value: Decimal.literal("0.02")
                            ),
                        ]
                    ),
                ]
            ),
            "官方網站": SeededOrderSource(
                fees: [],
                acceptedPaymentMethods: [
                    PersistedAcceptedPaymentMethod(
                        paymentMethodName: "信用卡",
                        fees: [
                            PersistedFeeItemValue(
                                feeItemName: "金流手續費",
                                value: Decimal.literal("0.0275")
                            ),
                        ]
                    ),
                ]
            ),
            "Instagram": SeededOrderSource(
                fees: [],
                acceptedPaymentMethods: [
                    PersistedAcceptedPaymentMethod(paymentMethodName: "銀行轉帳", fees: []),
                ]
            ),
            "代購社團": SeededOrderSource(fees: [], acceptedPaymentMethods: []),
        ]
        let seedContext = ModelContext(container)
        let seedData = BLUITestSeedData(context: seedContext)

        // When
        seedData.seed(.lookupsOnly, referenceDate: TestDependencies.fixedNow)
        try seedContext.save()

        // Then
        let context = ModelContext(container)
        let actualFeeItems = Dictionary(
            uniqueKeysWithValues: try context.fetch(FetchDescriptor<FeeItemRecord>()).map {
                (
                    $0.name,
                    SeededFeeItem(
                        calculation: $0.calculation,
                        rateBase: $0.rateBase,
                        rounding: $0.rounding,
                        defaultValue: $0.defaultValue,
                        appliesToNewOrders: $0.appliesToNewOrders
                    )
                )
            }
        )
        let actualOrderSources = Dictionary(
            uniqueKeysWithValues: try context.fetch(FetchDescriptor<OrderSourceRecord>()).map {
                (
                    $0.name,
                    SeededOrderSource(
                        fees: $0.fees,
                        acceptedPaymentMethods: $0.acceptedPaymentMethods
                    )
                )
            }
        )
        #expect(actualFeeItems == expectedFeeItems)
        #expect(actualOrderSources == expectedOrderSources)
    }

    // spectra-scenario: ui-test-launch-harness / Unknown profile falls back to empty
    /// 驗證無法辨識的種子情境解析出的組合寫入記憶體 store 後，各主檔、開團與訂單都沒有資料
    ///
    /// - Throws: 寫入或讀回 store 失敗時重新丟出 SwiftData 的錯誤
    /// - Note: 規格另要求記錄警告，警告以 `print` 輸出，測試觀察不到，這一段沒有被測試驗證
    @Test
    func seed_種子情境無法辨識_store維持空白() throws {
        // Given
        let container = TestContainerCreationLock.withLock {
            PersistenceContainer.makeInMemory(for: .testing)
        }
        let configuration = BLUITestConfiguration(
            arguments: ["-BLUITest", "-BLUITestSeed", "notAProfile"]
        )
        let seedContext = ModelContext(container)
        let seedData = BLUITestSeedData(context: seedContext)

        // When
        seedData.seed(configuration.seedProfile, referenceDate: TestDependencies.fixedNow)
        try seedContext.save()

        // Then
        let context = ModelContext(container)
        #expect(try context.fetchCount(FetchDescriptor<OrderRecord>()) == 0)
        #expect(try context.fetchCount(FetchDescriptor<OrderSourceRecord>()) == 0)
        #expect(try context.fetchCount(FetchDescriptor<CategoryRecord>()) == 0)
        #expect(try context.fetchCount(FetchDescriptor<PaymentMethodRecord>()) == 0)
        #expect(try context.fetchCount(FetchDescriptor<ReconciliationStatusRecord>()) == 0)
        #expect(try context.fetchCount(FetchDescriptor<FeeItemRecord>()) == 0)
        #expect(try context.fetchCount(FetchDescriptor<CampaignRecord>()) == 0)
    }
}

// MARK: - Nested Types

private extension BLUITestSeedDataTests {

    /// 讀回的一筆文字欄位：欄位名稱與文字值
    struct SeededValue: Sendable {

        /// 欄位名稱，格式為「型別.欄位」
        let field: String

        /// 欄位的文字值
        let value: String
    }

    /// 讀回的一筆費用項目主檔，列舉欄位保留持久層的原始字串
    struct SeededFeeItem: Equatable, Sendable {

        /// 計算方式的原始字串
        let calculation: String

        /// 比例基準的原始字串
        let rateBase: String

        /// 尾數處理的原始字串
        let rounding: String

        /// 帶入新訂單的預設值，比例存小數，固定金額存 TWD
        let defaultValue: Decimal

        /// 新訂單是否自動帶入
        let appliesToNewOrders: Bool
    }

    /// 讀回的一筆訂單來源設定：自身費用與接受的付款方式
    struct SeededOrderSource: Equatable, Sendable {

        /// 訂單來源自身的費用項目值
        let fees: [PersistedFeeItemValue]

        /// 接受的付款方式與各自的費用
        let acceptedPaymentMethods: [PersistedAcceptedPaymentMethod]
    }
}

// MARK: - Private Method

private extension BLUITestSeedDataTests {

    /// 讀回 store 中所有主檔名稱與訂單引用的主檔欄位
    ///
    /// - Parameter context: 查詢用的 `ModelContext`
    /// - Returns: 每個文字欄位的名稱與值
    /// - Throws: 讀取失敗時重新丟出 SwiftData 的錯誤
    func seededValues(in context: ModelContext) throws -> [SeededValue] {
        var values: [SeededValue] = []
        for record in try context.fetch(FetchDescriptor<OrderSourceRecord>()) {
            values.append(SeededValue(field: "OrderSourceRecord.name", value: record.name))
            values.append(
                contentsOf: record.fees.map {
                    SeededValue(field: "OrderSourceRecord.fees.feeItemName", value: $0.feeItemName)
                }
            )
            for method in record.acceptedPaymentMethods {
                values.append(
                    SeededValue(
                        field: "OrderSourceRecord.acceptedPaymentMethods.paymentMethodName",
                        value: method.paymentMethodName
                    )
                )
                values.append(
                    contentsOf: method.fees.map {
                        SeededValue(
                            field: "OrderSourceRecord.acceptedPaymentMethods.fees.feeItemName",
                            value: $0.feeItemName
                        )
                    }
                )
            }
        }
        for record in try context.fetch(FetchDescriptor<FeeItemRecord>()) {
            values.append(SeededValue(field: "FeeItemRecord.name", value: record.name))
        }
        for record in try context.fetch(FetchDescriptor<CategoryRecord>()) {
            values.append(SeededValue(field: "CategoryRecord.name", value: record.name))
        }
        for record in try context.fetch(FetchDescriptor<PaymentMethodRecord>()) {
            values.append(SeededValue(field: "PaymentMethodRecord.name", value: record.name))
        }
        for record in try context.fetch(FetchDescriptor<ReconciliationStatusRecord>()) {
            values.append(SeededValue(field: "ReconciliationStatusRecord.name", value: record.name))
        }
        for order in try context.fetch(FetchDescriptor<OrderRecord>()) {
            values.append(SeededValue(field: "OrderRecord.orderSource", value: order.orderSource))
            values.append(
                contentsOf: order.categories.map {
                    SeededValue(field: "OrderRecord.categories", value: $0)
                }
            )
            values.append(
                SeededValue(field: "OrderRecord.paymentMethod", value: order.paymentMethod)
            )
            values.append(
                SeededValue(
                    field: "OrderRecord.reconciliationStatus",
                    value: order.reconciliationStatus
                )
            )
            values.append(
                contentsOf: order.feeEntries.map {
                    SeededValue(field: "OrderRecord.feeEntries.name", value: $0.name)
                }
            )
        }
        return values
    }
}

#endif
