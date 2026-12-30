//
//  FeeBackfillRecordsDerivationTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/11/25.
//

import Foundation
import SwiftData
import Testing

@testable import BuyLedger

/// `FeeBackfillRecords` 的單元測試，涵蓋 V17 費率回填成費用項目、主檔記錄、訂單來源設定與訂單費用清單的規則
struct FeeBackfillRecordsDerivationTests {

    // spectra-scenario: schema-migration-plan / Orders and lookups after the migration / migrated values
    /// 驗證最近一張訂單的刷卡費率為 0 時，刷卡手續費預設值為 0，並建立三個欄位完整的費用項目
    ///
    /// - Throws: 容器建立、資料寫入、補空或讀取失敗時丟出錯誤
    @Test
    func fillMissing_範例表三筆訂單_刷卡預設值取最近訂單且三個費用項目欄位完整() throws {
        // Given
        let container = try makeMigratedValueContainer()
        let context = ModelContext(container)

        // When
        try FeeBackfillRecords(context: context).fillMissing()
        try context.save()

        // Then
        let content = try FeeBackfillRecordsTestSupport.readContent(from: context)
        #expect(content.feeItems == feeItems(cardDefaultValue: 0))
    }

    // spectra-scenario: schema-migration-plan / Orders and lookups after the migration / migrated values
    /// 驗證蝦皮取最近訂單 B 的費率，IG 的費率為 0 所以沒有費用，且各自接受的付款方式正確
    ///
    /// - Throws: 容器建立、資料寫入、補空或讀取失敗時丟出錯誤
    @Test
    func fillMissing_範例表三筆訂單_訂單來源設定取最近訂單的費率() throws {
        // Given
        let container = try makeMigratedValueContainer()
        let context = ModelContext(container)

        // When
        try FeeBackfillRecords(context: context).fillMissing()
        try context.save()

        // Then
        let content = try FeeBackfillRecordsTestSupport.readContent(from: context)
        #expect(
            content.orderSources == [
                "IG": FeeBackfillRecordsTestSupport.OrderSourceContent(
                    fees: [],
                    acceptedPaymentMethods: [
                        PersistedAcceptedPaymentMethod(paymentMethodName: "銀行轉帳", fees: []),
                    ]
                ),
                "蝦皮": FeeBackfillRecordsTestSupport.OrderSourceContent(
                    fees: [FeeBackfillRecordsTestSupport.platformFeeValue("0.06")],
                    acceptedPaymentMethods: [
                        PersistedAcceptedPaymentMethod(
                            paymentMethodName: "信用卡",
                            fees: [FeeBackfillRecordsTestSupport.paymentFeeValue("0.025")]
                        ),
                    ]
                ),
            ]
        )
    }

    // spectra-scenario: schema-migration-plan / Orders and lookups after the migration / migrated values
    /// 驗證每張訂單只依自己的三個費率建立費用清單，費率為 0 的訂單 C 沒有任何費用
    ///
    /// - Throws: 容器建立、資料寫入、補空或讀取失敗時丟出錯誤
    @Test
    func fillMissing_範例表三筆訂單_每張訂單依自己的費率建立費用清單() throws {
        // Given
        let container = try makeMigratedValueContainer()
        let context = ModelContext(container)

        // When
        try FeeBackfillRecords(context: context).fillMissing()
        try context.save()

        // Then
        let content = try FeeBackfillRecordsTestSupport.readContent(from: context)
        #expect(
            content.feeEntriesByOrderID == [
                "A": [
                    FeeBackfillRecordsTestSupport.cardFeeEntry("0.015"),
                    FeeBackfillRecordsTestSupport.platformFeeEntry("0.05"),
                    FeeBackfillRecordsTestSupport.paymentFeeEntry("0.02"),
                ],
                "B": [
                    FeeBackfillRecordsTestSupport.cardFeeEntry("0.015"),
                    FeeBackfillRecordsTestSupport.platformFeeEntry("0.06"),
                    FeeBackfillRecordsTestSupport.paymentFeeEntry("0.025"),
                ],
                "C": [],
            ]
        )
    }

    // spectra-scenario: schema-migration-plan / Orders and lookups after the migration / migrated values
    /// 驗證訂單用到的名稱主檔都已存在時，不產生要重建的主檔記錄
    ///
    /// - Throws: 容器建立、資料寫入、補空或讀取失敗時丟出錯誤
    @Test
    func fillMissing_範例表三筆訂單的名稱皆在主檔_沒有缺少的名稱() throws {
        // Given
        let container = try makeMigratedValueContainer()
        let context = ModelContext(container)

        // When
        try FeeBackfillRecords(context: context).fillMissing()
        try context.save()

        // Then
        let content = try FeeBackfillRecordsTestSupport.readContent(from: context)
        #expect(content.orderSourceCount == 2)
        #expect(Set(content.orderSources.keys) == ["蝦皮", "IG"])
        #expect(content.paymentMethodCount == 2)
        #expect(Set(content.paymentMethodFlags.keys) == ["信用卡", "銀行轉帳"])
    }

    // spectra-scenario: schema-migration-plan / Names used only by orders get records
    /// 驗證訂單 D 用到主檔沒有的訂單來源與付款方式時，兩者各補建一筆主檔記錄
    ///
    /// - Throws: 容器建立、資料寫入、補空或讀取失敗時丟出錯誤
    @Test
    func fillMissing_訂單使用主檔沒有的名稱_列出缺少的訂單來源與付款方式() throws {
        // Given
        let container = try makeOrderDContainer()
        let context = ModelContext(container)

        // When
        try FeeBackfillRecords(context: context).fillMissing()
        try context.save()

        // Then
        let content = try FeeBackfillRecordsTestSupport.readContent(from: context)
        #expect(content.orderSourceCount == 2)
        #expect(Set(content.orderSources.keys) == ["蝦皮", "IG"])
        #expect(content.paymentMethodCount == 2)
        #expect(Set(content.paymentMethodFlags.keys) == ["信用卡", "街口支付"])
    }

    // spectra-scenario: schema-migration-plan / Names used only by orders get records
    /// 驗證主檔缺少的訂單來源仍有設定，且接受同一張訂單上的付款方式
    ///
    /// - Throws: 容器建立、資料寫入、補空或讀取失敗時丟出錯誤
    @Test
    func fillMissing_訂單使用主檔沒有的名稱_訂單來源接受該付款方式且沒有費用() throws {
        // Given
        let container = try makeOrderDContainer()
        let context = ModelContext(container)

        // When
        try FeeBackfillRecords(context: context).fillMissing()
        try context.save()

        // Then
        let content = try FeeBackfillRecordsTestSupport.readContent(from: context)
        #expect(
            content.orderSources == [
                "蝦皮": FeeBackfillRecordsTestSupport.OrderSourceContent(
                    fees: [],
                    acceptedPaymentMethods: []
                ),
                "IG": FeeBackfillRecordsTestSupport.OrderSourceContent(
                    fees: [],
                    acceptedPaymentMethods: [
                        PersistedAcceptedPaymentMethod(paymentMethodName: "街口支付", fees: []),
                    ]
                ),
            ]
        )
    }

    // spectra-scenario: schema-migration-plan / Names used only by orders get records
    /// 驗證訂單 D 除了費用清單外不受影響，只有費率不為 0 的刷卡手續費
    ///
    /// - Throws: 容器建立、資料寫入、補空或讀取失敗時丟出錯誤
    @Test
    func fillMissing_訂單使用主檔沒有的名稱_訂單只增加費率不為零的費用() throws {
        // Given
        let container = try makeOrderDContainer()
        let context = ModelContext(container)

        // When
        try FeeBackfillRecords(context: context).fillMissing()
        try context.save()

        // Then
        let content = try FeeBackfillRecordsTestSupport.readContent(from: context)
        #expect(
            content.feeEntriesByOrderID == [
                "D": [FeeBackfillRecordsTestSupport.cardFeeEntry("0.015")],
            ]
        )
    }

    /// 驗證最近一張訂單的刷卡費率為 0 時，即使更早的訂單費率不為 0，預設值仍為 0
    ///
    /// - Throws: 容器建立、資料寫入、補空或讀取失敗時丟出錯誤
    @Test
    func fillMissing_最近訂單刷卡費率為零_刷卡預設值為零() throws {
        // Given
        let container = try FeeBackfillRecordsTestSupport.makeInMemoryContainer()
        let context = ModelContext(container)
        insertLookups(orderSourceNames: ["蝦皮"], paymentMethodNames: ["信用卡"], into: context)
        FeeBackfillRecordsTestSupport.insertOrder(
            id: "O1",
            date: FeeBackfillRecordsTestSupport.date(year: 2026, month: 5, day: 1),
            orderSource: "蝦皮",
            paymentMethod: "信用卡",
            cardFeeRate: Decimal.literal("0.02"),
            into: context
        )
        FeeBackfillRecordsTestSupport.insertOrder(
            id: "O2",
            date: FeeBackfillRecordsTestSupport.date(year: 2026, month: 6, day: 1),
            orderSource: "蝦皮",
            paymentMethod: "信用卡",
            cardFeeRate: 0,
            into: context
        )
        try context.save()

        // When
        try FeeBackfillRecords(context: context).fillMissing()
        try context.save()

        // Then
        let content = try FeeBackfillRecordsTestSupport.readContent(from: context)
        #expect(content.feeItems == feeItems(cardDefaultValue: 0))
    }

    /// 驗證訂單來源最近一張訂單的平台費率為 0 時，即使更早的訂單費率不為 0，也不建立平台手續費
    ///
    /// - Throws: 容器建立、資料寫入、補空或讀取失敗時丟出錯誤
    @Test
    func fillMissing_最近訂單平台費率為零_訂單來源沒有平台手續費() throws {
        // Given
        let container = try FeeBackfillRecordsTestSupport.makeInMemoryContainer()
        let context = ModelContext(container)
        insertLookups(orderSourceNames: ["蝦皮"], paymentMethodNames: ["信用卡"], into: context)
        FeeBackfillRecordsTestSupport.insertOrder(
            id: "O1",
            date: FeeBackfillRecordsTestSupport.date(year: 2026, month: 5, day: 1),
            orderSource: "蝦皮",
            paymentMethod: "信用卡",
            platformFeeRate: Decimal.literal("0.05"),
            paymentFeeRate: Decimal.literal("0.02"),
            into: context
        )
        FeeBackfillRecordsTestSupport.insertOrder(
            id: "O2",
            date: FeeBackfillRecordsTestSupport.date(year: 2026, month: 6, day: 1),
            orderSource: "蝦皮",
            paymentMethod: "信用卡",
            platformFeeRate: 0,
            paymentFeeRate: Decimal.literal("0.02"),
            into: context
        )
        try context.save()

        // When
        try FeeBackfillRecords(context: context).fillMissing()
        try context.save()

        // Then
        let content = try FeeBackfillRecordsTestSupport.readContent(from: context)
        #expect(
            content.orderSources == [
                "蝦皮": FeeBackfillRecordsTestSupport.OrderSourceContent(
                    fees: [],
                    acceptedPaymentMethods: [
                        PersistedAcceptedPaymentMethod(
                            paymentMethodName: "信用卡",
                            fees: [FeeBackfillRecordsTestSupport.paymentFeeValue("0.02")]
                        ),
                    ]
                ),
            ]
        )
    }

    /// 驗證組合最近一張訂單的金流費率為 0 時，即使更早的訂單費率不為 0，也不建立金流手續費
    ///
    /// - Throws: 容器建立、資料寫入、補空或讀取失敗時丟出錯誤
    @Test
    func fillMissing_最近訂單金流費率為零_接受的付款方式沒有金流手續費() throws {
        // Given
        let container = try FeeBackfillRecordsTestSupport.makeInMemoryContainer()
        let context = ModelContext(container)
        insertLookups(orderSourceNames: ["蝦皮"], paymentMethodNames: ["信用卡"], into: context)
        FeeBackfillRecordsTestSupport.insertOrder(
            id: "O1",
            date: FeeBackfillRecordsTestSupport.date(year: 2026, month: 5, day: 1),
            orderSource: "蝦皮",
            paymentMethod: "信用卡",
            platformFeeRate: Decimal.literal("0.05"),
            paymentFeeRate: Decimal.literal("0.02"),
            into: context
        )
        FeeBackfillRecordsTestSupport.insertOrder(
            id: "O2",
            date: FeeBackfillRecordsTestSupport.date(year: 2026, month: 6, day: 1),
            orderSource: "蝦皮",
            paymentMethod: "信用卡",
            platformFeeRate: Decimal.literal("0.05"),
            paymentFeeRate: 0,
            into: context
        )
        try context.save()

        // When
        try FeeBackfillRecords(context: context).fillMissing()
        try context.save()

        // Then
        let content = try FeeBackfillRecordsTestSupport.readContent(from: context)
        #expect(
            content.orderSources == [
                "蝦皮": FeeBackfillRecordsTestSupport.OrderSourceContent(
                    fees: [FeeBackfillRecordsTestSupport.platformFeeValue("0.05")],
                    acceptedPaymentMethods: [
                        PersistedAcceptedPaymentMethod(paymentMethodName: "信用卡", fees: []),
                    ]
                ),
            ]
        )
    }

    /// 驗證訂單自己的費率為 0 的費用不建立，只保留費率不為 0 的費用
    ///
    /// - Throws: 容器建立、資料寫入、補空或讀取失敗時丟出錯誤
    @Test
    func fillMissing_訂單費率為零_費用清單略過該筆() throws {
        // Given
        let container = try FeeBackfillRecordsTestSupport.makeInMemoryContainer()
        let context = ModelContext(container)
        insertLookups(orderSourceNames: ["蝦皮"], paymentMethodNames: ["信用卡"], into: context)
        FeeBackfillRecordsTestSupport.insertOrder(
            id: "O1",
            date: FeeBackfillRecordsTestSupport.date(year: 2026, month: 6, day: 1),
            orderSource: "蝦皮",
            paymentMethod: "信用卡",
            cardFeeRate: 0,
            platformFeeRate: Decimal.literal("0.03"),
            paymentFeeRate: 0,
            into: context
        )
        try context.save()

        // When
        try FeeBackfillRecords(context: context).fillMissing()
        try context.save()

        // Then
        let content = try FeeBackfillRecordsTestSupport.readContent(from: context)
        #expect(
            content.feeEntriesByOrderID == [
                "O1": [FeeBackfillRecordsTestSupport.platformFeeEntry("0.03")],
            ]
        )
    }

    /// 驗證訂單來源為空字串時，不建立該來源的設定與組合，但訂單仍依自己的費率建立費用清單
    ///
    /// - Throws: 容器建立、資料寫入、補空或讀取失敗時丟出錯誤
    @Test
    func fillMissing_訂單來源為空字串_不建設定與組合但訂單照建費用() throws {
        // Given
        let container = try FeeBackfillRecordsTestSupport.makeInMemoryContainer()
        let context = ModelContext(container)
        insertLookups(orderSourceNames: [], paymentMethodNames: ["信用卡"], into: context)
        FeeBackfillRecordsTestSupport.insertOrder(
            id: "E",
            date: FeeBackfillRecordsTestSupport.date(year: 2026, month: 6, day: 1),
            orderSource: "",
            paymentMethod: "信用卡",
            cardFeeRate: Decimal.literal("0.015"),
            platformFeeRate: Decimal.literal("0.05"),
            paymentFeeRate: Decimal.literal("0.02"),
            into: context
        )
        try context.save()

        // When
        try FeeBackfillRecords(context: context).fillMissing()
        try context.save()

        // Then
        let content = try FeeBackfillRecordsTestSupport.readContent(from: context)
        #expect(content.orderSources == [:])
        #expect(
            content.feeEntriesByOrderID == [
                "E": [
                    FeeBackfillRecordsTestSupport.cardFeeEntry("0.015"),
                    FeeBackfillRecordsTestSupport.platformFeeEntry("0.05"),
                    FeeBackfillRecordsTestSupport.paymentFeeEntry("0.02"),
                ],
            ]
        )
    }

    /// 驗證付款方式為空字串時，不建立組合，訂單來源的平台手續費仍照建，空字串不補建付款方式記錄
    ///
    /// - Throws: 容器建立、資料寫入、補空或讀取失敗時丟出錯誤
    @Test
    func fillMissing_付款方式為空字串_不建組合但訂單來源平台費照建() throws {
        // Given
        let container = try FeeBackfillRecordsTestSupport.makeInMemoryContainer()
        let context = ModelContext(container)
        insertLookups(orderSourceNames: ["蝦皮"], paymentMethodNames: [], into: context)
        FeeBackfillRecordsTestSupport.insertOrder(
            id: "F",
            date: FeeBackfillRecordsTestSupport.date(year: 2026, month: 6, day: 1),
            orderSource: "蝦皮",
            paymentMethod: "",
            platformFeeRate: Decimal.literal("0.05"),
            paymentFeeRate: Decimal.literal("0.02"),
            into: context
        )
        try context.save()

        // When
        try FeeBackfillRecords(context: context).fillMissing()
        try context.save()

        // Then
        let content = try FeeBackfillRecordsTestSupport.readContent(from: context)
        #expect(
            content.orderSources == [
                "蝦皮": FeeBackfillRecordsTestSupport.OrderSourceContent(
                    fees: [FeeBackfillRecordsTestSupport.platformFeeValue("0.05")],
                    acceptedPaymentMethods: []
                ),
            ]
        )
        #expect(content.paymentMethodCount == 0)
    }

    /// 驗證訂單來源為空字串、付款方式不為空字串且主檔沒有時，付款方式仍補建主檔記錄
    ///
    /// - Throws: 容器建立、資料寫入、補空或讀取失敗時丟出錯誤
    @Test
    func fillMissing_訂單來源為空字串且付款方式不在主檔_付款方式仍列入缺少名稱() throws {
        // Given
        let container = try FeeBackfillRecordsTestSupport.makeInMemoryContainer()
        let context = ModelContext(container)
        FeeBackfillRecordsTestSupport.insertOrder(
            id: "G",
            date: FeeBackfillRecordsTestSupport.date(year: 2026, month: 6, day: 1),
            orderSource: "",
            paymentMethod: "街口支付",
            into: context
        )
        try context.save()

        // When
        try FeeBackfillRecords(context: context).fillMissing()
        try context.save()

        // Then
        let content = try FeeBackfillRecordsTestSupport.readContent(from: context)
        #expect(content.orderSourceCount == 0)
        #expect(content.paymentMethodCount == 1)
        #expect(Set(content.paymentMethodFlags.keys) == ["街口支付"])
        #expect(content.orderSources == [:])
    }

    /// 驗證四張訂單日期相同時，識別碼最大的訂單決定刷卡預設值、平台費與金流費，與資料列的插入順序無關
    ///
    /// - Parameter insertionOrder: 四張訂單識別碼插入資料庫的順序，識別碼最大者不在最前也不在最後
    /// - Throws: 容器建立、資料寫入、補空或讀取失敗時丟出錯誤
    /// - Note: SwiftData 的讀取順序不由插入順序決定，兩組插入順序只是多取樣，比序被改壞時不保證每次都抓到
    @Test(arguments: [
        ["ORDER-2", "ORDER-4", "ORDER-1", "ORDER-3"],
        ["ORDER-3", "ORDER-1", "ORDER-4", "ORDER-2"],
    ])
    func fillMissing_四張訂單日期相同_識別碼最大者的費率勝出(insertionOrder: [String]) throws {
        // Given
        let date = FeeBackfillRecordsTestSupport.date(year: 2026, month: 6, day: 1)
        let ratesByOrderID: [String: (card: Decimal, platform: Decimal, payment: Decimal)] = [
            "ORDER-1": (
                card: Decimal.literal("0.01"),
                platform: Decimal.literal("0.03"),
                payment: Decimal.literal("0.04")
            ),
            "ORDER-2": (
                card: Decimal.literal("0.002"),
                platform: Decimal.literal("0.01"),
                payment: Decimal.literal("0.02")
            ),
            "ORDER-3": (
                card: Decimal.literal("0.015"),
                platform: Decimal.literal("0.04"),
                payment: Decimal.literal("0.05")
            ),
            "ORDER-4": (
                card: Decimal.literal("0.02"),
                platform: Decimal.literal("0.05"),
                payment: Decimal.literal("0.06")
            ),
        ]
        let container = try FeeBackfillRecordsTestSupport.makeInMemoryContainer()
        let context = ModelContext(container)
        insertLookups(orderSourceNames: ["蝦皮"], paymentMethodNames: ["信用卡"], into: context)
        for orderID in insertionOrder {
            let rates = try #require(ratesByOrderID[orderID])
            FeeBackfillRecordsTestSupport.insertOrder(
                id: orderID,
                date: date,
                orderSource: "蝦皮",
                paymentMethod: "信用卡",
                cardFeeRate: rates.card,
                platformFeeRate: rates.platform,
                paymentFeeRate: rates.payment,
                into: context
            )
        }
        try context.save()

        // When
        try FeeBackfillRecords(context: context).fillMissing()
        try context.save()

        // Then
        let content = try FeeBackfillRecordsTestSupport.readContent(from: context)
        #expect(content.feeItems == feeItems(cardDefaultValue: Decimal.literal("0.02")))
        #expect(
            content.orderSources == [
                "蝦皮": FeeBackfillRecordsTestSupport.OrderSourceContent(
                    fees: [FeeBackfillRecordsTestSupport.platformFeeValue("0.05")],
                    acceptedPaymentMethods: [
                        PersistedAcceptedPaymentMethod(
                            paymentMethodName: "信用卡",
                            fees: [FeeBackfillRecordsTestSupport.paymentFeeValue("0.06")]
                        ),
                    ]
                ),
            ]
        )
    }

    /// 驗證同一個訂單來源搭配兩種付款方式時，兩種付款方式都列入接受清單並依名稱排序，各自取該組合最近訂單的金流費率
    ///
    /// - Throws: 容器建立、資料寫入、補空或讀取失敗時丟出錯誤
    @Test
    func fillMissing_同一來源搭配兩種付款方式_各自建立接受的付款方式() throws {
        // Given
        let container = try FeeBackfillRecordsTestSupport.makeInMemoryContainer()
        let context = ModelContext(container)
        insertLookups(orderSourceNames: ["蝦皮"], paymentMethodNames: ["信用卡", "銀行轉帳"], into: context)
        FeeBackfillRecordsTestSupport.insertOrder(
            id: "O1",
            date: FeeBackfillRecordsTestSupport.date(year: 2026, month: 5, day: 1),
            orderSource: "蝦皮",
            paymentMethod: "銀行轉帳",
            platformFeeRate: Decimal.literal("0.05"),
            paymentFeeRate: Decimal.literal("0.01"),
            into: context
        )
        FeeBackfillRecordsTestSupport.insertOrder(
            id: "O2",
            date: FeeBackfillRecordsTestSupport.date(year: 2026, month: 6, day: 1),
            orderSource: "蝦皮",
            paymentMethod: "信用卡",
            platformFeeRate: Decimal.literal("0.05"),
            paymentFeeRate: Decimal.literal("0.02"),
            into: context
        )
        try context.save()

        // When
        try FeeBackfillRecords(context: context).fillMissing()
        try context.save()

        // Then
        let content = try FeeBackfillRecordsTestSupport.readContent(from: context)
        #expect(
            content.orderSources == [
                "蝦皮": FeeBackfillRecordsTestSupport.OrderSourceContent(
                    fees: [FeeBackfillRecordsTestSupport.platformFeeValue("0.05")],
                    acceptedPaymentMethods: [
                        PersistedAcceptedPaymentMethod(
                            paymentMethodName: "信用卡",
                            fees: [FeeBackfillRecordsTestSupport.paymentFeeValue("0.02")]
                        ),
                        PersistedAcceptedPaymentMethod(
                            paymentMethodName: "銀行轉帳",
                            fees: [FeeBackfillRecordsTestSupport.paymentFeeValue("0.01")]
                        ),
                    ]
                ),
            ]
        )
    }

    /// 驗證某個付款方式組合的最近訂單比訂單來源的最近訂單更早時，平台費率取來源的最近訂單，金流費率取該組合自己的最近訂單
    ///
    /// - Throws: 容器建立、資料寫入、補空或讀取失敗時丟出錯誤
    @Test
    func fillMissing_組合最近訂單早於來源最近訂單_平台費取來源最近金流費取組合最近() throws {
        // Given
        let container = try FeeBackfillRecordsTestSupport.makeInMemoryContainer()
        let context = ModelContext(container)
        insertLookups(orderSourceNames: ["蝦皮"], paymentMethodNames: ["信用卡", "銀行轉帳"], into: context)
        FeeBackfillRecordsTestSupport.insertOrder(
            id: "O1",
            date: FeeBackfillRecordsTestSupport.date(year: 2026, month: 6, day: 1),
            orderSource: "蝦皮",
            paymentMethod: "信用卡",
            platformFeeRate: Decimal.literal("0.05"),
            paymentFeeRate: Decimal.literal("0.02"),
            into: context
        )
        FeeBackfillRecordsTestSupport.insertOrder(
            id: "O2",
            date: FeeBackfillRecordsTestSupport.date(year: 2026, month: 6, day: 2),
            orderSource: "蝦皮",
            paymentMethod: "銀行轉帳",
            platformFeeRate: Decimal.literal("0.06"),
            paymentFeeRate: Decimal.literal("0.03"),
            into: context
        )
        try context.save()

        // When
        try FeeBackfillRecords(context: context).fillMissing()
        try context.save()

        // Then
        let content = try FeeBackfillRecordsTestSupport.readContent(from: context)
        #expect(
            content.orderSources == [
                "蝦皮": FeeBackfillRecordsTestSupport.OrderSourceContent(
                    fees: [FeeBackfillRecordsTestSupport.platformFeeValue("0.06")],
                    acceptedPaymentMethods: [
                        PersistedAcceptedPaymentMethod(
                            paymentMethodName: "信用卡",
                            fees: [FeeBackfillRecordsTestSupport.paymentFeeValue("0.02")]
                        ),
                        PersistedAcceptedPaymentMethod(
                            paymentMethodName: "銀行轉帳",
                            fees: [FeeBackfillRecordsTestSupport.paymentFeeValue("0.03")]
                        ),
                    ]
                ),
            ]
        )
    }

    /// 驗證沒有任何訂單時，仍建立三個預設值為 0 的費用項目，其餘內容維持原樣
    ///
    /// - Throws: 容器建立、資料寫入、補空或讀取失敗時丟出錯誤
    @Test
    func fillMissing_沒有訂單_三個費用項目預設值為零且其餘輸出為空() throws {
        // Given
        let container = try FeeBackfillRecordsTestSupport.makeInMemoryContainer()
        let context = ModelContext(container)
        insertLookups(orderSourceNames: ["蝦皮"], paymentMethodNames: ["信用卡"], into: context)
        try context.save()

        // When
        try FeeBackfillRecords(context: context).fillMissing()
        try context.save()

        // Then
        let content = try FeeBackfillRecordsTestSupport.readContent(from: context)
        #expect(content.feeItems == feeItems(cardDefaultValue: 0))
        #expect(content.orderCount == 0)
        #expect(content.feeEntriesByOrderID == [:])
        #expect(content.orderSourceCount == 1)
        #expect(
            content.orderSources == [
                "蝦皮": FeeBackfillRecordsTestSupport.OrderSourceContent(
                    fees: [],
                    acceptedPaymentMethods: []
                ),
            ]
        )
        #expect(content.paymentMethodCount == 1)
        #expect(Set(content.paymentMethodFlags.keys) == ["信用卡"])
    }
}

// MARK: - Private Method

private extension FeeBackfillRecordsDerivationTests {

    /// 建立只含三張範例訂單的 V18 記憶體資料庫
    ///
    /// - Returns: 含訂單 A、B、C 與已存在的訂單來源、付款方式主檔的容器
    /// - Throws: 容器建立或資料寫入失敗時丟出錯誤
    /// - Note: A 與 B 是蝦皮的信用卡訂單，C 是最近的 IG 銀行轉帳訂單且費率都為 0
    func makeMigratedValueContainer() throws -> ModelContainer {
        let container = try FeeBackfillRecordsTestSupport.makeInMemoryContainer()
        let context = ModelContext(container)
        insertLookups(
            orderSourceNames: ["蝦皮", "IG"],
            paymentMethodNames: ["信用卡", "銀行轉帳"],
            into: context
        )
        FeeBackfillRecordsTestSupport.insertOrder(
            id: "A",
            date: FeeBackfillRecordsTestSupport.date(year: 2026, month: 5, day: 1),
            orderSource: "蝦皮",
            paymentMethod: "信用卡",
            cardFeeRate: Decimal.literal("0.015"),
            platformFeeRate: Decimal.literal("0.05"),
            paymentFeeRate: Decimal.literal("0.02"),
            into: context
        )
        FeeBackfillRecordsTestSupport.insertOrder(
            id: "B",
            date: FeeBackfillRecordsTestSupport.date(year: 2026, month: 6, day: 1),
            orderSource: "蝦皮",
            paymentMethod: "信用卡",
            cardFeeRate: Decimal.literal("0.015"),
            platformFeeRate: Decimal.literal("0.06"),
            paymentFeeRate: Decimal.literal("0.025"),
            into: context
        )
        FeeBackfillRecordsTestSupport.insertOrder(
            id: "C",
            date: FeeBackfillRecordsTestSupport.date(year: 2026, month: 6, day: 2),
            orderSource: "IG",
            paymentMethod: "銀行轉帳",
            into: context
        )
        try context.save()
        return container
    }

    /// 插入已存在於主檔的訂單來源與付款方式
    ///
    /// - Parameters:
    ///   - orderSourceNames: 主檔已有的訂單來源名稱
    ///   - paymentMethodNames: 主檔已有的付款方式名稱
    ///   - context: 插入記錄的資料庫 `context`，呼叫端負責之後 `save()`
    func insertLookups(
        orderSourceNames: [String],
        paymentMethodNames: [String],
        into context: ModelContext
    ) {
        for name in orderSourceNames {
            context.insert(OrderSourceRecord(name: name))
        }
        for name in paymentMethodNames {
            context.insert(BuyLedgerSchemaV18.PaymentMethodRecord(name: name))
        }
    }

    /// 建立三個費用項目的預期欄位，依名稱排序
    ///
    /// - Parameter cardDefaultValue: 刷卡手續費預期的預設值
    /// - Returns: 刷卡、平台、金流三個費用項目
    func feeItems(cardDefaultValue: Decimal) -> [FeeBackfillRecordsTestSupport.FeeItemContent] {
        [
            FeeBackfillRecordsTestSupport.FeeItemContent(
                name: "刷卡手續費",
                calculation: "rate",
                rateBase: "foreignCardPayment",
                rounding: "unrounded",
                defaultValue: cardDefaultValue,
                appliesToNewOrders: true
            ),
            FeeBackfillRecordsTestSupport.FeeItemContent(
                name: "平台手續費",
                calculation: "rate",
                rateBase: "chargedAmount",
                rounding: "roundUp",
                defaultValue: 0,
                appliesToNewOrders: false
            ),
            FeeBackfillRecordsTestSupport.FeeItemContent(
                name: "金流手續費",
                calculation: "rate",
                rateBase: "chargedAmount",
                rounding: "unrounded",
                defaultValue: 0,
                appliesToNewOrders: false
            ),
        ]
    }

    /// 建立只含訂單 D 的 V18 記憶體資料庫
    ///
    /// - Returns: 含訂單 D 與蝦皮、信用卡主檔的容器
    /// - Throws: 容器建立或資料寫入失敗時丟出錯誤
    /// - Note: 訂單 D 用到的 IG 與街口支付都不在主檔，且只有刷卡費率
    func makeOrderDContainer() throws -> ModelContainer {
        let container = try FeeBackfillRecordsTestSupport.makeInMemoryContainer()
        let context = ModelContext(container)
        insertLookups(orderSourceNames: ["蝦皮"], paymentMethodNames: ["信用卡"], into: context)
        FeeBackfillRecordsTestSupport.insertOrder(
            id: "D",
            date: FeeBackfillRecordsTestSupport.date(year: 2026, month: 7, day: 1),
            orderSource: "IG",
            paymentMethod: "街口支付",
            cardFeeRate: Decimal.literal("0.015"),
            into: context
        )
        try context.save()
        return container
    }
}
