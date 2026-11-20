//
//  FeeBackfillTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/11/18.
//

import Foundation
import Testing

@testable import BuyLedger

/// `FeeBackfill` 的單元測試，涵蓋 V17 費率回填成費用項目、主檔記錄、訂單來源設定與訂單費用清單的規則
struct FeeBackfillTests {

    // spectra-scenario: schema-migration-plan / Orders and lookups after the migration / migrated values
    /// 驗證最近一張訂單的刷卡費率為 0 時，刷卡手續費預設值為 0，並建立三個欄位完整的費用項目
    @Test
    func backfill_範例表三筆訂單_刷卡預設值取最近訂單且三個費用項目欄位完整() {
        // Given
        let orders = migratedValueOrders()

        // When
        let output = FeeBackfill.backfill(
            orders: orders,
            existingOrderSourceNames: ["蝦皮", "IG"],
            existingPaymentMethodNames: ["信用卡", "銀行轉帳"]
        )

        // Then
        #expect(output.feeItems == feeItems(cardDefaultValue: 0))
    }

    // spectra-scenario: schema-migration-plan / Orders and lookups after the migration / migrated values
    /// 驗證蝦皮取最近訂單 B 的費率，IG 的費率為 0 所以沒有費用，且各自接受的付款方式正確
    @Test
    func backfill_範例表三筆訂單_訂單來源設定取最近訂單的費率() {
        // Given
        let orders = migratedValueOrders()

        // When
        let output = FeeBackfill.backfill(
            orders: orders,
            existingOrderSourceNames: ["蝦皮", "IG"],
            existingPaymentMethodNames: ["信用卡", "銀行轉帳"]
        )

        // Then
        #expect(
            output.orderSourceConfigurations == [
                FeeBackfill.OrderSourceConfiguration(
                    orderSourceName: "IG",
                    fees: [],
                    acceptedPaymentMethods: [
                        PersistedAcceptedPaymentMethod(paymentMethodName: "銀行轉帳", fees: []),
                    ]
                ),
                FeeBackfill.OrderSourceConfiguration(
                    orderSourceName: "蝦皮",
                    fees: [FeeBackfillTestSupport.platformFeeValue("0.06")],
                    acceptedPaymentMethods: [
                        PersistedAcceptedPaymentMethod(
                            paymentMethodName: "信用卡",
                            fees: [FeeBackfillTestSupport.paymentFeeValue("0.025")]
                        ),
                    ]
                ),
            ]
        )
    }

    // spectra-scenario: schema-migration-plan / Orders and lookups after the migration / migrated values
    /// 驗證每張訂單只依自己的三個費率建立費用清單，費率為 0 的訂單 C 沒有任何費用
    @Test
    func backfill_範例表三筆訂單_每張訂單依自己的費率建立費用清單() {
        // Given
        let orders = migratedValueOrders()

        // When
        let output = FeeBackfill.backfill(
            orders: orders,
            existingOrderSourceNames: ["蝦皮", "IG"],
            existingPaymentMethodNames: ["信用卡", "銀行轉帳"]
        )

        // Then
        #expect(
            output.feeEntriesByOrderID == [
                "A": [
                    FeeBackfillTestSupport.cardFeeEntry("0.015"),
                    FeeBackfillTestSupport.platformFeeEntry("0.05"),
                    FeeBackfillTestSupport.paymentFeeEntry("0.02"),
                ],
                "B": [
                    FeeBackfillTestSupport.cardFeeEntry("0.015"),
                    FeeBackfillTestSupport.platformFeeEntry("0.06"),
                    FeeBackfillTestSupport.paymentFeeEntry("0.025"),
                ],
                "C": [],
            ]
        )
    }

    // spectra-scenario: schema-migration-plan / Orders and lookups after the migration / migrated values
    /// 驗證訂單用到的名稱主檔都已存在時，不產生要重建的主檔記錄
    @Test
    func backfill_範例表三筆訂單的名稱皆在主檔_沒有缺少的名稱() {
        // Given
        let orders = migratedValueOrders()

        // When
        let output = FeeBackfill.backfill(
            orders: orders,
            existingOrderSourceNames: ["蝦皮", "IG"],
            existingPaymentMethodNames: ["信用卡", "銀行轉帳"]
        )

        // Then
        #expect(output.missingOrderSourceNames == [])
        #expect(output.missingPaymentMethodNames == [])
    }

    // spectra-scenario: schema-migration-plan / Names used only by orders get records
    /// 驗證訂單 D 用到主檔沒有的訂單來源與付款方式時，兩者各列入缺少的名稱
    @Test
    func backfill_訂單使用主檔沒有的名稱_列出缺少的訂單來源與付款方式() {
        // Given
        let orders = [orderD()]

        // When
        let output = FeeBackfill.backfill(
            orders: orders,
            existingOrderSourceNames: ["蝦皮"],
            existingPaymentMethodNames: ["信用卡"]
        )

        // Then
        #expect(output.missingOrderSourceNames == ["IG"])
        #expect(output.missingPaymentMethodNames == ["街口支付"])
    }

    // spectra-scenario: schema-migration-plan / Names used only by orders get records
    /// 驗證主檔缺少的訂單來源仍有設定，且接受同一張訂單上的付款方式
    @Test
    func backfill_訂單使用主檔沒有的名稱_訂單來源接受該付款方式且沒有費用() {
        // Given
        let orders = [orderD()]

        // When
        let output = FeeBackfill.backfill(
            orders: orders,
            existingOrderSourceNames: ["蝦皮"],
            existingPaymentMethodNames: ["信用卡"]
        )

        // Then
        #expect(
            output.orderSourceConfigurations == [
                FeeBackfill.OrderSourceConfiguration(
                    orderSourceName: "IG",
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
    @Test
    func backfill_訂單使用主檔沒有的名稱_訂單只增加費率不為零的費用() {
        // Given
        let orders = [orderD()]

        // When
        let output = FeeBackfill.backfill(
            orders: orders,
            existingOrderSourceNames: ["蝦皮"],
            existingPaymentMethodNames: ["信用卡"]
        )

        // Then
        #expect(output.feeEntriesByOrderID == ["D": [FeeBackfillTestSupport.cardFeeEntry("0.015")]])
    }

    /// 驗證最近一張訂單的刷卡費率為 0 時，即使更早的訂單費率不為 0，預設值仍為 0
    @Test
    func backfill_最近訂單刷卡費率為零_刷卡預設值為零() {
        // Given
        let orders = [
            orderRow(
                id: "O1",
                date: FeeBackfillTestSupport.date(year: 2026, month: 5, day: 1),
                orderSource: "蝦皮",
                paymentMethod: "信用卡",
                cardFeeRate: Decimal.literal("0.02")
            ),
            orderRow(
                id: "O2",
                date: FeeBackfillTestSupport.date(year: 2026, month: 6, day: 1),
                orderSource: "蝦皮",
                paymentMethod: "信用卡",
                cardFeeRate: 0
            ),
        ]

        // When
        let output = FeeBackfill.backfill(
            orders: orders,
            existingOrderSourceNames: ["蝦皮"],
            existingPaymentMethodNames: ["信用卡"]
        )

        // Then
        #expect(output.feeItems == feeItems(cardDefaultValue: 0))
    }

    /// 驗證訂單來源最近一張訂單的平台費率為 0 時，即使更早的訂單費率不為 0，也不建立平台手續費
    @Test
    func backfill_最近訂單平台費率為零_訂單來源沒有平台手續費() {
        // Given
        let orders = [
            orderRow(
                id: "O1",
                date: FeeBackfillTestSupport.date(year: 2026, month: 5, day: 1),
                orderSource: "蝦皮",
                paymentMethod: "信用卡",
                platformFeeRate: Decimal.literal("0.05"),
                paymentFeeRate: Decimal.literal("0.02")
            ),
            orderRow(
                id: "O2",
                date: FeeBackfillTestSupport.date(year: 2026, month: 6, day: 1),
                orderSource: "蝦皮",
                paymentMethod: "信用卡",
                platformFeeRate: 0,
                paymentFeeRate: Decimal.literal("0.02")
            ),
        ]

        // When
        let output = FeeBackfill.backfill(
            orders: orders,
            existingOrderSourceNames: ["蝦皮"],
            existingPaymentMethodNames: ["信用卡"]
        )

        // Then
        #expect(
            output.orderSourceConfigurations == [
                FeeBackfill.OrderSourceConfiguration(
                    orderSourceName: "蝦皮",
                    fees: [],
                    acceptedPaymentMethods: [
                        PersistedAcceptedPaymentMethod(
                            paymentMethodName: "信用卡",
                            fees: [FeeBackfillTestSupport.paymentFeeValue("0.02")]
                        ),
                    ]
                ),
            ]
        )
    }

    /// 驗證組合最近一張訂單的金流費率為 0 時，即使更早的訂單費率不為 0，也不建立金流手續費
    @Test
    func backfill_最近訂單金流費率為零_接受的付款方式沒有金流手續費() {
        // Given
        let orders = [
            orderRow(
                id: "O1",
                date: FeeBackfillTestSupport.date(year: 2026, month: 5, day: 1),
                orderSource: "蝦皮",
                paymentMethod: "信用卡",
                platformFeeRate: Decimal.literal("0.05"),
                paymentFeeRate: Decimal.literal("0.02")
            ),
            orderRow(
                id: "O2",
                date: FeeBackfillTestSupport.date(year: 2026, month: 6, day: 1),
                orderSource: "蝦皮",
                paymentMethod: "信用卡",
                platformFeeRate: Decimal.literal("0.05"),
                paymentFeeRate: 0
            ),
        ]

        // When
        let output = FeeBackfill.backfill(
            orders: orders,
            existingOrderSourceNames: ["蝦皮"],
            existingPaymentMethodNames: ["信用卡"]
        )

        // Then
        #expect(
            output.orderSourceConfigurations == [
                FeeBackfill.OrderSourceConfiguration(
                    orderSourceName: "蝦皮",
                    fees: [FeeBackfillTestSupport.platformFeeValue("0.05")],
                    acceptedPaymentMethods: [
                        PersistedAcceptedPaymentMethod(paymentMethodName: "信用卡", fees: []),
                    ]
                ),
            ]
        )
    }

    /// 驗證訂單自己的費率為 0 的費用不建立，只保留費率不為 0 的費用
    @Test
    func backfill_訂單費率為零_費用清單略過該筆() {
        // Given
        let orders = [
            orderRow(
                id: "O1",
                date: FeeBackfillTestSupport.date(year: 2026, month: 6, day: 1),
                orderSource: "蝦皮",
                paymentMethod: "信用卡",
                cardFeeRate: 0,
                platformFeeRate: Decimal.literal("0.03"),
                paymentFeeRate: 0
            ),
        ]

        // When
        let output = FeeBackfill.backfill(
            orders: orders,
            existingOrderSourceNames: ["蝦皮"],
            existingPaymentMethodNames: ["信用卡"]
        )

        // Then
        #expect(
            output.feeEntriesByOrderID == ["O1": [FeeBackfillTestSupport.platformFeeEntry("0.03")]]
        )
    }

    /// 驗證訂單來源為空字串時，不建立該來源的設定與組合，但訂單仍依自己的費率建立費用清單
    @Test
    func backfill_訂單來源為空字串_不建設定與組合但訂單照建費用() {
        // Given
        let orders = [
            orderRow(
                id: "E",
                date: FeeBackfillTestSupport.date(year: 2026, month: 6, day: 1),
                orderSource: "",
                paymentMethod: "信用卡",
                cardFeeRate: Decimal.literal("0.015"),
                platformFeeRate: Decimal.literal("0.05"),
                paymentFeeRate: Decimal.literal("0.02")
            ),
        ]

        // When
        let output = FeeBackfill.backfill(
            orders: orders,
            existingOrderSourceNames: [],
            existingPaymentMethodNames: ["信用卡"]
        )

        // Then
        #expect(output.orderSourceConfigurations == [])
        #expect(
            output.feeEntriesByOrderID == [
                "E": [
                    FeeBackfillTestSupport.cardFeeEntry("0.015"),
                    FeeBackfillTestSupport.platformFeeEntry("0.05"),
                    FeeBackfillTestSupport.paymentFeeEntry("0.02"),
                ],
            ]
        )
    }

    /// 驗證付款方式為空字串時，不建立組合，訂單來源的平台手續費仍照建，空字串不列入缺少的名稱
    @Test
    func backfill_付款方式為空字串_不建組合但訂單來源平台費照建() {
        // Given
        let orders = [
            orderRow(
                id: "F",
                date: FeeBackfillTestSupport.date(year: 2026, month: 6, day: 1),
                orderSource: "蝦皮",
                paymentMethod: "",
                platformFeeRate: Decimal.literal("0.05"),
                paymentFeeRate: Decimal.literal("0.02")
            ),
        ]

        // When
        let output = FeeBackfill.backfill(
            orders: orders,
            existingOrderSourceNames: ["蝦皮"],
            existingPaymentMethodNames: []
        )

        // Then
        #expect(
            output.orderSourceConfigurations == [
                FeeBackfill.OrderSourceConfiguration(
                    orderSourceName: "蝦皮",
                    fees: [FeeBackfillTestSupport.platformFeeValue("0.05")],
                    acceptedPaymentMethods: []
                ),
            ]
        )
        #expect(output.missingPaymentMethodNames == [])
    }

    /// 驗證訂單來源為空字串、付款方式不為空字串且主檔沒有時，付款方式仍列入缺少的名稱
    @Test
    func backfill_訂單來源為空字串且付款方式不在主檔_付款方式仍列入缺少名稱() {
        // Given
        let orders = [
            orderRow(
                id: "G",
                date: FeeBackfillTestSupport.date(year: 2026, month: 6, day: 1),
                orderSource: "",
                paymentMethod: "街口支付"
            ),
        ]

        // When
        let output = FeeBackfill.backfill(
            orders: orders,
            existingOrderSourceNames: [],
            existingPaymentMethodNames: []
        )

        // Then
        #expect(output.missingOrderSourceNames == [])
        #expect(output.missingPaymentMethodNames == ["街口支付"])
        #expect(output.orderSourceConfigurations == [])
    }

    /// 驗證兩張訂單日期相同時，識別碼較大的訂單決定刷卡預設值、平台費與金流費，與輸入順序無關
    ///
    /// - Parameter isLargerIDFirst: 識別碼較大的訂單是否排在輸入陣列的前面
    @Test(arguments: [true, false])
    func backfill_兩張訂單日期相同_識別碼較大者的費率勝出(isLargerIDFirst: Bool) {
        // Given
        let date = FeeBackfillTestSupport.date(year: 2026, month: 6, day: 1)
        let smallerIdOrder = orderRow(
            id: "ORDER-1",
            date: date,
            orderSource: "蝦皮",
            paymentMethod: "信用卡",
            cardFeeRate: Decimal.literal("0.01"),
            platformFeeRate: Decimal.literal("0.03"),
            paymentFeeRate: Decimal.literal("0.04")
        )
        let largerIdOrder = orderRow(
            id: "ORDER-2",
            date: date,
            orderSource: "蝦皮",
            paymentMethod: "信用卡",
            cardFeeRate: Decimal.literal("0.02"),
            platformFeeRate: Decimal.literal("0.05"),
            paymentFeeRate: Decimal.literal("0.06")
        )
        let orders: [FeeBackfill.OrderRow]
        if isLargerIDFirst {
            orders = [largerIdOrder, smallerIdOrder]
        } else {
            orders = [smallerIdOrder, largerIdOrder]
        }

        // When
        let output = FeeBackfill.backfill(
            orders: orders,
            existingOrderSourceNames: ["蝦皮"],
            existingPaymentMethodNames: ["信用卡"]
        )

        // Then
        #expect(output.feeItems == feeItems(cardDefaultValue: Decimal.literal("0.02")))
        #expect(
            output.orderSourceConfigurations == [
                FeeBackfill.OrderSourceConfiguration(
                    orderSourceName: "蝦皮",
                    fees: [FeeBackfillTestSupport.platformFeeValue("0.05")],
                    acceptedPaymentMethods: [
                        PersistedAcceptedPaymentMethod(
                            paymentMethodName: "信用卡",
                            fees: [FeeBackfillTestSupport.paymentFeeValue("0.06")]
                        ),
                    ]
                ),
            ]
        )
    }

    /// 驗證同一個訂單來源搭配兩種付款方式時，兩種付款方式都列入接受清單並依名稱排序，各自取該組合最近訂單的金流費率
    @Test
    func backfill_同一來源搭配兩種付款方式_各自建立接受的付款方式() {
        // Given
        let orders = [
            orderRow(
                id: "O1",
                date: FeeBackfillTestSupport.date(year: 2026, month: 5, day: 1),
                orderSource: "蝦皮",
                paymentMethod: "銀行轉帳",
                platformFeeRate: Decimal.literal("0.05"),
                paymentFeeRate: Decimal.literal("0.01")
            ),
            orderRow(
                id: "O2",
                date: FeeBackfillTestSupport.date(year: 2026, month: 6, day: 1),
                orderSource: "蝦皮",
                paymentMethod: "信用卡",
                platformFeeRate: Decimal.literal("0.05"),
                paymentFeeRate: Decimal.literal("0.02")
            ),
        ]

        // When
        let output = FeeBackfill.backfill(
            orders: orders,
            existingOrderSourceNames: ["蝦皮"],
            existingPaymentMethodNames: ["信用卡", "銀行轉帳"]
        )

        // Then
        #expect(
            output.orderSourceConfigurations == [
                FeeBackfill.OrderSourceConfiguration(
                    orderSourceName: "蝦皮",
                    fees: [FeeBackfillTestSupport.platformFeeValue("0.05")],
                    acceptedPaymentMethods: [
                        PersistedAcceptedPaymentMethod(
                            paymentMethodName: "信用卡",
                            fees: [FeeBackfillTestSupport.paymentFeeValue("0.02")]
                        ),
                        PersistedAcceptedPaymentMethod(
                            paymentMethodName: "銀行轉帳",
                            fees: [FeeBackfillTestSupport.paymentFeeValue("0.01")]
                        ),
                    ]
                ),
            ]
        )
    }

    /// 驗證某個付款方式組合的最近訂單比訂單來源的最近訂單更早時，平台費率取來源的最近訂單，金流費率取該組合自己的最近訂單
    @Test
    func backfill_組合最近訂單早於來源最近訂單_平台費取來源最近金流費取組合最近() {
        // Given
        let orders = [
            orderRow(
                id: "O1",
                date: FeeBackfillTestSupport.date(year: 2026, month: 6, day: 1),
                orderSource: "蝦皮",
                paymentMethod: "信用卡",
                platformFeeRate: Decimal.literal("0.05"),
                paymentFeeRate: Decimal.literal("0.02")
            ),
            orderRow(
                id: "O2",
                date: FeeBackfillTestSupport.date(year: 2026, month: 6, day: 2),
                orderSource: "蝦皮",
                paymentMethod: "銀行轉帳",
                platformFeeRate: Decimal.literal("0.06"),
                paymentFeeRate: Decimal.literal("0.03")
            ),
        ]

        // When
        let output = FeeBackfill.backfill(
            orders: orders,
            existingOrderSourceNames: ["蝦皮"],
            existingPaymentMethodNames: ["信用卡", "銀行轉帳"]
        )

        // Then
        #expect(
            output.orderSourceConfigurations == [
                FeeBackfill.OrderSourceConfiguration(
                    orderSourceName: "蝦皮",
                    fees: [FeeBackfillTestSupport.platformFeeValue("0.06")],
                    acceptedPaymentMethods: [
                        PersistedAcceptedPaymentMethod(
                            paymentMethodName: "信用卡",
                            fees: [FeeBackfillTestSupport.paymentFeeValue("0.02")]
                        ),
                        PersistedAcceptedPaymentMethod(
                            paymentMethodName: "銀行轉帳",
                            fees: [FeeBackfillTestSupport.paymentFeeValue("0.03")]
                        ),
                    ]
                ),
            ]
        )
    }

    /// 驗證沒有任何訂單時，仍建立三個預設值為 0 的費用項目，其餘輸出為空
    @Test
    func backfill_沒有訂單_三個費用項目預設值為零且其餘輸出為空() {
        // Given
        let orders: [FeeBackfill.OrderRow] = []

        // When
        let output = FeeBackfill.backfill(
            orders: orders,
            existingOrderSourceNames: ["蝦皮"],
            existingPaymentMethodNames: ["信用卡"]
        )

        // Then
        #expect(
            output == FeeBackfill.Output(
                feeItems: feeItems(cardDefaultValue: 0),
                missingOrderSourceNames: [],
                missingPaymentMethodNames: [],
                orderSourceConfigurations: [],
                feeEntriesByOrderID: [:]
            )
        )
    }
}

// MARK: - Private Method

private extension FeeBackfillTests {

    /// 建立三張範例訂單：A 與 B 是蝦皮的信用卡訂單，C 是最近的 IG 銀行轉帳訂單且費率都為 0
    ///
    /// - Returns: 訂單 A、B、C
    func migratedValueOrders() -> [FeeBackfill.OrderRow] {
        [
            orderRow(
                id: "A",
                date: FeeBackfillTestSupport.date(year: 2026, month: 5, day: 1),
                orderSource: "蝦皮",
                paymentMethod: "信用卡",
                cardFeeRate: Decimal.literal("0.015"),
                platformFeeRate: Decimal.literal("0.05"),
                paymentFeeRate: Decimal.literal("0.02")
            ),
            orderRow(
                id: "B",
                date: FeeBackfillTestSupport.date(year: 2026, month: 6, day: 1),
                orderSource: "蝦皮",
                paymentMethod: "信用卡",
                cardFeeRate: Decimal.literal("0.015"),
                platformFeeRate: Decimal.literal("0.06"),
                paymentFeeRate: Decimal.literal("0.025")
            ),
            orderRow(
                id: "C",
                date: FeeBackfillTestSupport.date(year: 2026, month: 6, day: 2),
                orderSource: "IG",
                paymentMethod: "銀行轉帳"
            ),
        ]
    }

    /// 建立回填輸入的訂單，未指定的費率為 0
    ///
    /// - Parameters:
    ///   - id: 訂單識別碼
    ///   - date: 訂單日期
    ///   - orderSource: 訂單來源名稱
    ///   - paymentMethod: 付款方式名稱
    ///   - cardFeeRate: 刷卡手續費率
    ///   - platformFeeRate: 平台手續費率
    ///   - paymentFeeRate: 金流手續費率
    /// - Returns: 回填輸入的訂單
    func orderRow(
        id: String,
        date: Date,
        orderSource: String,
        paymentMethod: String,
        cardFeeRate: Decimal = 0,
        platformFeeRate: Decimal = 0,
        paymentFeeRate: Decimal = 0
    ) -> FeeBackfill.OrderRow {
        FeeBackfill.OrderRow(
            id: id,
            date: date,
            orderSource: orderSource,
            paymentMethod: paymentMethod,
            cardFeeRate: cardFeeRate,
            platformFeeRate: platformFeeRate,
            paymentFeeRate: paymentFeeRate
        )
    }

    /// 建立三個費用項目的預期欄位，依刷卡、平台、金流的順序
    ///
    /// - Parameter cardDefaultValue: 刷卡手續費預期的預設值
    /// - Returns: 三個費用項目
    func feeItems(cardDefaultValue: Decimal) -> [FeeBackfill.FeeItemRow] {
        [
            FeeBackfill.FeeItemRow(
                name: "刷卡手續費",
                calculation: "rate",
                rateBase: "foreignCardPayment",
                rounding: "unrounded",
                defaultValue: cardDefaultValue,
                appliesToNewOrders: true
            ),
            FeeBackfill.FeeItemRow(
                name: "平台手續費",
                calculation: "rate",
                rateBase: "chargedAmount",
                rounding: "roundUp",
                defaultValue: 0,
                appliesToNewOrders: false
            ),
            FeeBackfill.FeeItemRow(
                name: "金流手續費",
                calculation: "rate",
                rateBase: "chargedAmount",
                rounding: "unrounded",
                defaultValue: 0,
                appliesToNewOrders: false
            ),
        ]
    }

    /// 建立訂單 D：IG 與街口支付都不在主檔，只有刷卡費率
    ///
    /// - Returns: 訂單 D
    func orderD() -> FeeBackfill.OrderRow {
        orderRow(
            id: "D",
            date: FeeBackfillTestSupport.date(year: 2026, month: 7, day: 1),
            orderSource: "IG",
            paymentMethod: "街口支付",
            cardFeeRate: Decimal.literal("0.015")
        )
    }
}
