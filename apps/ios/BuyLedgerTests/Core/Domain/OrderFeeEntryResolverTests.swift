//
//  OrderFeeEntryResolverTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/11/18.
//

import Foundation
import Testing

@testable import BuyLedger

/// `OrderFeeEntryResolver` 的單元測試，涵蓋新訂單帶入、選訂單來源、選付款方式與換來源時的付款方式保留或清空
struct OrderFeeEntryResolverTests {

    // MARK: - Properties

    /// 訂單上手動新增的包材費，來源為其他
    private static let packagingFeeEntry = OrderFeeEntry(
        name: "包材費",
        calculation: .fixedAmount,
        rateBase: .chargedAmount,
        rounding: .unrounded,
        value: Decimal.literal("30"),
        origin: .other
    )

    /// 換來源的兩列範例：蝦皮信用卡換到官網時保留付款方式並換成新組合的金流費，換到 IG 時清空付款方式與其費用
    private static let switchingCases: [SwitchingCase] = [
        SwitchingCase(
            orderSource: "官網",
            expectedPaymentMethod: "信用卡",
            expectedEntries: [
                packagingFeeEntry,
                OrderFeeEntry(
                    name: "金流手續費",
                    calculation: .rate,
                    rateBase: .chargedAmount,
                    rounding: .unrounded,
                    value: Decimal.literal("0.0275"),
                    origin: .paymentMethod
                ),
            ]
        ),
        SwitchingCase(
            orderSource: "IG",
            expectedPaymentMethod: "",
            expectedEntries: [packagingFeeEntry]
        ),
    ]

    /// 費用項目主檔：刷卡手續費套用於新訂單，其餘項目只在訂單來源或付款方式組合中帶入
    private let feeItems: [FeeItemInfo] = [
        FeeItemInfo.fixture(
            name: "刷卡手續費",
            rateBase: .foreignCardPayment,
            defaultValue: Decimal.literal("0.015"),
            appliesToNewOrders: true
        ),
        FeeItemInfo.fixture(name: "平台手續費", defaultValue: Decimal.literal("0.05")),
        FeeItemInfo.fixture(name: "金流手續費", defaultValue: Decimal.literal("0.02")),
        FeeItemInfo.fixture(
            name: "包材費",
            calculation: .fixedAmount,
            defaultValue: Decimal.literal("30")
        ),
        FeeItemInfo.fixture(
            name: "運費",
            calculation: .fixedAmount,
            defaultValue: Decimal.literal("20")
        ),
    ]

    /// 訂單來源主檔：蝦皮接受信用卡與銀行轉帳，官網接受信用卡但金流費率不同，IG 只接受銀行轉帳
    private let orderSources: [OrderSourceInfo] = [
        OrderSourceInfo.fixture(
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
                AcceptedPaymentMethod(
                    paymentMethodName: "銀行轉帳",
                    fees: [
                        FeeItemValue(feeItemName: "運費", value: Decimal.literal("10")),
                    ]
                ),
            ]
        ),
        OrderSourceInfo.fixture(
            name: "官網",
            acceptedPaymentMethods: [
                AcceptedPaymentMethod(
                    paymentMethodName: "信用卡",
                    fees: [
                        FeeItemValue(feeItemName: "金流手續費", value: Decimal.literal("0.0275")),
                    ]
                ),
            ]
        ),
        OrderSourceInfo.fixture(
            name: "IG",
            acceptedPaymentMethods: [
                AcceptedPaymentMethod(paymentMethodName: "銀行轉帳", fees: []),
            ]
        ),
    ]

    /// 由蝦皮帶入的平台手續費
    private let shopeePlatformFeeEntry = OrderFeeEntry(
        name: "平台手續費",
        calculation: .rate,
        rateBase: .chargedAmount,
        rounding: .unrounded,
        value: Decimal.literal("0.05"),
        origin: .orderSource
    )

    /// 由蝦皮信用卡組合帶入的金流手續費
    private let shopeeCreditCardFeeEntry = OrderFeeEntry(
        name: "金流手續費",
        calculation: .rate,
        rateBase: .chargedAmount,
        rounding: .unrounded,
        value: Decimal.literal("0.02"),
        origin: .paymentMethod
    )

    /// 驗證新訂單只帶入套用於新訂單的費用項目，依名稱排序，數值取預設值且來源為其他
    @Test
    func newOrderEntries_套用於新訂單的項目_依名稱排序帶入() {
        // Given
        let newOrderFeeItems = [
            FeeItemInfo.fixture(
                name: "運費",
                calculation: .fixedAmount,
                defaultValue: Decimal.literal("20"),
                appliesToNewOrders: true
            ),
            FeeItemInfo.fixture(
                name: "金流手續費",
                rounding: .roundDown,
                defaultValue: Decimal.literal("0.02"),
                appliesToNewOrders: true
            ),
            FeeItemInfo.fixture(
                name: "包材費",
                calculation: .fixedAmount,
                defaultValue: Decimal.literal("30"),
                appliesToNewOrders: true
            ),
            FeeItemInfo.fixture(name: "平台手續費", defaultValue: Decimal.literal("0.05")),
        ]

        // When
        let entries = OrderFeeEntryResolver.newOrderEntries(feeItems: newOrderFeeItems)

        // Then
        #expect(
            entries == [
                Self.packagingFeeEntry,
                OrderFeeEntry(
                    name: "金流手續費",
                    calculation: .rate,
                    rateBase: .chargedAmount,
                    rounding: .roundDown,
                    value: Decimal.literal("0.02"),
                    origin: .other
                ),
                OrderFeeEntry(
                    name: "運費",
                    calculation: .fixedAmount,
                    rateBase: .chargedAmount,
                    rounding: .unrounded,
                    value: Decimal.literal("20"),
                    origin: .other
                ),
            ]
        )
    }

    // spectra-scenario: order-fee-items / Selecting the order source and payment method brings in their fees
    /// 驗證已選蝦皮的訂單再選信用卡時，保留刷卡與訂單來源的費用，並接上付款方式組合的費用
    @Test
    func selectingPaymentMethod_已選訂單來源後選付款方式_帶入付款方式組合的費用() {
        // Given
        let cardFeeEntry = OrderFeeEntry(
            name: "刷卡手續費",
            calculation: .rate,
            rateBase: .foreignCardPayment,
            rounding: .unrounded,
            value: Decimal.literal("0.015"),
            origin: .other
        )
        let entries = [cardFeeEntry, shopeePlatformFeeEntry]

        // When
        let result = OrderFeeEntryResolver.selectingPaymentMethod(
            "信用卡",
            entries: entries,
            orderSource: "蝦皮",
            feeItems: feeItems,
            orderSources: orderSources
        )

        // Then
        #expect(result == [cardFeeEntry, shopeePlatformFeeEntry, shopeeCreditCardFeeEntry])
    }

    // spectra-scenario: order-fee-items / A brought-in fee replaces a same-name entry
    /// 驗證訂單上手動新增的平台手續費，被訂單來源帶入的同名費用取代，並改用訂單來源作為來源
    @Test
    func selectingOrderSource_帶入費用與既有同名費用_以帶入設定取代() {
        // Given
        let entries = [
            OrderFeeEntry(
                name: "平台手續費",
                calculation: .rate,
                rateBase: .chargedAmount,
                rounding: .unrounded,
                value: Decimal.literal("0.03"),
                origin: .other
            ),
        ]

        // When
        let resolution = OrderFeeEntryResolver.selectingOrderSource(
            "蝦皮",
            entries: entries,
            paymentMethod: "",
            feeItems: feeItems,
            orderSources: orderSources
        )

        // Then
        #expect(resolution.entries == [shopeePlatformFeeEntry])
    }

    /// 驗證既有同名費用的算法、基準與尾數處理和主檔不同時，被取代後改用主檔的算法、基準與尾數處理，數值與來源取自訂單來源的設定
    @Test
    func selectingOrderSource_既有同名費用的算法與主檔不同_改用主檔的算法基準與尾數處理() {
        // Given
        let entries = [
            OrderFeeEntry(
                name: "平台手續費",
                calculation: .fixedAmount,
                rateBase: .foreignCardPayment,
                rounding: .roundUp,
                value: Decimal.literal("15"),
                origin: .other
            ),
        ]

        // When
        let resolution = OrderFeeEntryResolver.selectingOrderSource(
            "蝦皮",
            entries: entries,
            paymentMethod: "",
            feeItems: feeItems,
            orderSources: orderSources
        )

        // Then
        #expect(resolution.entries == [shopeePlatformFeeEntry])
    }

    /// 驗證被取代的同名費用留在原本的位置，前後的費用不受影響
    @Test
    func selectingOrderSource_帶入費用與既有同名費用_就地取代並保留位置() {
        // Given
        let entries = [
            Self.packagingFeeEntry,
            OrderFeeEntry(
                name: "平台手續費",
                calculation: .rate,
                rateBase: .chargedAmount,
                rounding: .unrounded,
                value: Decimal.literal("0.03"),
                origin: .other
            ),
            OrderFeeEntry(
                name: "運費",
                calculation: .fixedAmount,
                rateBase: .chargedAmount,
                rounding: .unrounded,
                value: Decimal.literal("20"),
                origin: .other
            ),
        ]

        // When
        let resolution = OrderFeeEntryResolver.selectingOrderSource(
            "蝦皮",
            entries: entries,
            paymentMethod: "",
            feeItems: feeItems,
            orderSources: orderSources
        )

        // Then
        #expect(resolution.entries == [entries[0], shopeePlatformFeeEntry, entries[2]])
    }

    // spectra-scenario: order-fee-items / Switching between sources / order source switches
    /// 驗證換訂單來源時，付款方式仍被新來源接受則保留並換成新組合的費用，不接受則清空付款方式與其費用，包材費兩種情況都保留
    ///
    /// - Parameter testCase: 換到的訂單來源，以及預期的付款方式與費用清單
    @Test(arguments: OrderFeeEntryResolverTests.switchingCases)
    func selectingOrderSource_從蝦皮信用卡換來源_付款方式與費用依範例處理(testCase: SwitchingCase) {
        // Given
        let entries = [
            Self.packagingFeeEntry,
            shopeePlatformFeeEntry,
            shopeeCreditCardFeeEntry,
        ]

        // When
        let resolution = OrderFeeEntryResolver.selectingOrderSource(
            testCase.orderSource,
            entries: entries,
            paymentMethod: "信用卡",
            feeItems: feeItems,
            orderSources: orderSources
        )

        // Then
        #expect(resolution.paymentMethod == testCase.expectedPaymentMethod)
        #expect(resolution.entries == testCase.expectedEntries)
    }

    /// 驗證訂單來源設定的費用項目若已不在主檔中，帶入時略過該筆，其餘費用照常帶入
    @Test
    func selectingOrderSource_設定的費用項目已刪除_略過該筆() {
        // Given
        let sourcesWithDeletedFee = [
            OrderSourceInfo.fixture(
                name: "網拍",
                fees: [
                    FeeItemValue(feeItemName: "已刪除費用", value: Decimal.literal("0.01")),
                    FeeItemValue(feeItemName: "平台手續費", value: Decimal.literal("0.05")),
                ]
            ),
        ]

        // When
        let resolution = OrderFeeEntryResolver.selectingOrderSource(
            "網拍",
            entries: [],
            paymentMethod: "",
            feeItems: feeItems,
            orderSources: sourcesWithDeletedFee
        )

        // Then
        #expect(resolution.entries == [shopeePlatformFeeEntry])
    }

    /// 驗證選擇新付款方式時，舊付款方式組合的費用被移除，新組合的費用接在最後，其他來源的費用保留
    @Test
    func selectingPaymentMethod_選擇新付款方式_移除舊組合的費用並帶入新組合() {
        // Given
        let entries = [
            Self.packagingFeeEntry,
            shopeePlatformFeeEntry,
            shopeeCreditCardFeeEntry,
        ]

        // When
        let result = OrderFeeEntryResolver.selectingPaymentMethod(
            "銀行轉帳",
            entries: entries,
            orderSource: "蝦皮",
            feeItems: feeItems,
            orderSources: orderSources
        )

        // Then
        #expect(
            result == [
                entries[0],
                entries[1],
                OrderFeeEntry(
                    name: "運費",
                    calculation: .fixedAmount,
                    rateBase: .chargedAmount,
                    rounding: .unrounded,
                    value: Decimal.literal("10"),
                    origin: .paymentMethod
                ),
            ]
        )
    }

    /// 驗證選擇的訂單來源不在主檔中時，視為沒有費用且不接受任何付款方式，來源費用與付款方式的費用一併移除
    @Test
    func selectingOrderSource_找不到的訂單來源_移除來源費用並清空付款方式() {
        // Given
        let entries = [
            Self.packagingFeeEntry,
            shopeePlatformFeeEntry,
            shopeeCreditCardFeeEntry,
        ]

        // When
        let resolution = OrderFeeEntryResolver.selectingOrderSource(
            "不存在的來源",
            entries: entries,
            paymentMethod: "信用卡",
            feeItems: feeItems,
            orderSources: orderSources
        )

        // Then
        #expect(resolution.entries == [entries[0]])
        #expect(resolution.paymentMethod == "")
    }

    // spectra-scenario: order-editor-options / Adding an other cost offers only fee items not yet on the order
    /// 驗證費用清單已有刷卡手續費時，可加入的費用項目排除它，並依名稱排序列出包材費與運費
    @Test
    func addableFeeItems_清單已有刷卡手續費_排除該項目並依名稱排序() {
        // Given
        let cardFeeItem = FeeItemInfo.fixture(name: "刷卡手續費")
        let packagingFeeItem = FeeItemInfo.fixture(name: "包材費", calculation: .fixedAmount)
        let shippingFeeItem = FeeItemInfo.fixture(name: "運費", calculation: .fixedAmount)
        let entries = [
            OrderFeeEntry(
                name: "刷卡手續費",
                calculation: .rate,
                rateBase: .foreignCardPayment,
                rounding: .unrounded,
                value: Decimal.literal("0.015"),
                origin: .other
            ),
        ]

        // When
        let addableItems = OrderFeeEntryResolver.addableFeeItems(
            feeItems: [cardFeeItem, shippingFeeItem, packagingFeeItem],
            entries: entries
        )

        // Then
        #expect(addableItems == [packagingFeeItem, shippingFeeItem])
    }

    /// 驗證費用清單為空時，可加入的費用項目是全部主檔項目，依名稱排序
    @Test
    func addableFeeItems_清單為空_回傳全部主檔項目並依名稱排序() {
        // Given
        let shippingFeeItem = FeeItemInfo.fixture(name: "運費", calculation: .fixedAmount)
        let paymentFeeItem = FeeItemInfo.fixture(name: "金流手續費")
        let packagingFeeItem = FeeItemInfo.fixture(name: "包材費", calculation: .fixedAmount)

        // When
        let addableItems = OrderFeeEntryResolver.addableFeeItems(
            feeItems: [shippingFeeItem, paymentFeeItem, packagingFeeItem],
            entries: []
        )

        // Then
        #expect(addableItems == [packagingFeeItem, paymentFeeItem, shippingFeeItem])
    }

    /// 驗證主檔項目都已在費用清單內時，沒有可加入的費用項目
    @Test
    func addableFeeItems_主檔項目都已在清單_回傳空陣列() {
        // Given
        let packagingFeeItem = FeeItemInfo.fixture(name: "包材費", calculation: .fixedAmount)

        // When
        let addableItems = OrderFeeEntryResolver.addableFeeItems(
            feeItems: [packagingFeeItem],
            entries: [Self.packagingFeeEntry]
        )

        // Then
        #expect(addableItems == [])
    }

    /// 驗證費用清單有主檔已刪除的名稱時，不影響其餘主檔項目的列出
    @Test
    func addableFeeItems_清單有主檔沒有的名稱_其餘主檔項目照常列出() {
        // Given
        let paymentFeeItem = FeeItemInfo.fixture(name: "金流手續費")
        let shippingFeeItem = FeeItemInfo.fixture(name: "運費", calculation: .fixedAmount)

        // When
        let addableItems = OrderFeeEntryResolver.addableFeeItems(
            feeItems: [shippingFeeItem, paymentFeeItem],
            entries: [Self.packagingFeeEntry]
        )

        // Then
        #expect(addableItems == [paymentFeeItem, shippingFeeItem])
    }

    /// 驗證訂單來源接受的付款方式依名稱自然排序 (A2 排在 A10 前)，不依主檔設定的順序
    @Test
    func acceptedPaymentMethodNames_接受清單未排序_依名稱自然排序() {
        // Given
        let unsortedSources = [
            OrderSourceInfo.fixture(
                name: "蝦皮",
                acceptedPaymentMethods: [
                    AcceptedPaymentMethod(paymentMethodName: "A10", fees: []),
                    AcceptedPaymentMethod(paymentMethodName: "B1", fees: []),
                    AcceptedPaymentMethod(paymentMethodName: "A2", fees: []),
                ]
            ),
        ]

        // When
        let names = OrderFeeEntryResolver.acceptedPaymentMethodNames(
            of: "蝦皮",
            orderSources: unsortedSources
        )

        // Then
        #expect(names == ["A2", "A10", "B1"])
    }

    /// 驗證只列出指定訂單來源接受的付款方式，其他來源接受的付款方式不列入
    @Test
    func acceptedPaymentMethodNames_主檔有多個訂單來源_只列出指定來源接受的付款方式() {
        // Given
        let sources = [
            OrderSourceInfo.fixture(
                name: "蝦皮",
                acceptedPaymentMethods: [AcceptedPaymentMethod(paymentMethodName: "A1", fees: [])]
            ),
            OrderSourceInfo.fixture(
                name: "IG",
                acceptedPaymentMethods: [AcceptedPaymentMethod(paymentMethodName: "B1", fees: [])]
            ),
        ]

        // When
        let names = OrderFeeEntryResolver.acceptedPaymentMethodNames(
            of: "IG",
            orderSources: sources
        )

        // Then
        #expect(names == ["B1"])
    }

    /// 驗證訂單來源為空白，或不在訂單來源主檔時，沒有接受的付款方式
    ///
    /// - Parameter orderSource: 訂單來源名稱，空白或不在主檔
    @Test(arguments: ["", "不存在的來源"])
    func acceptedPaymentMethodNames_來源為空或不在主檔_回傳空陣列(orderSource: String) {
        // Given

        // When
        let names = OrderFeeEntryResolver.acceptedPaymentMethodNames(
            of: orderSource,
            orderSources: orderSources
        )

        // Then
        #expect(names == [])
    }

    // spectra-scenario: order-editor-options / Adding an other cost offers only fee items not yet on the order
    /// 驗證加入主檔中尚未在清單的費用項目時，費用接在清單最後，算法、基準與尾數處理取自費用項目，數值取預設值且來源為其他
    @Test
    func addingFeeItem_主檔項目尚未在清單_接在最後並帶入預設值() {
        // Given
        let cardFeeItem = FeeItemInfo.fixture(
            name: "刷卡手續費",
            rateBase: .foreignCardPayment,
            rounding: .roundUp,
            defaultValue: Decimal.literal("0.015")
        )
        let shippingFeeItem = FeeItemInfo.fixture(name: "運費", calculation: .fixedAmount)

        // When
        let result = OrderFeeEntryResolver.addingFeeItem(
            named: "刷卡手續費",
            to: [Self.packagingFeeEntry],
            feeItems: [shippingFeeItem, cardFeeItem]
        )

        // Then
        #expect(
            result == [
                Self.packagingFeeEntry,
                OrderFeeEntry(
                    name: "刷卡手續費",
                    calculation: .rate,
                    rateBase: .foreignCardPayment,
                    rounding: .roundUp,
                    value: Decimal.literal("0.015"),
                    origin: .other
                ),
            ]
        )
    }

    // spectra-scenario: order-editor-options / Adding an other cost offers only fee items not yet on the order
    /// 驗證名稱已在費用清單內時原樣回傳，不重複加入同名費用，也不以預設值覆蓋使用者改過的數值
    @Test
    func addingFeeItem_名稱已在清單_原樣回傳() {
        // Given
        let entries = [Self.packagingFeeEntry]
        let packagingFeeItem = FeeItemInfo.fixture(
            name: "包材費",
            calculation: .fixedAmount,
            defaultValue: Decimal.literal("99")
        )

        // When
        let result = OrderFeeEntryResolver.addingFeeItem(
            named: "包材費",
            to: entries,
            feeItems: [packagingFeeItem]
        )

        // Then
        #expect(result == entries)
    }

    /// 驗證名稱在費用項目主檔找不到時原樣回傳
    @Test
    func addingFeeItem_主檔找不到名稱_原樣回傳() {
        // Given
        let entries = [Self.packagingFeeEntry]

        // When
        let result = OrderFeeEntryResolver.addingFeeItem(
            named: "已刪除費用",
            to: entries,
            feeItems: [FeeItemInfo.fixture(name: "運費", calculation: .fixedAmount)]
        )

        // Then
        #expect(result == entries)
    }
}

// MARK: - Nested Types

extension OrderFeeEntryResolverTests {

    /// 換訂單來源的一列範例，預期付款方式與費用清單以字面值記載
    struct SwitchingCase: Sendable {

        /// 換到的訂單來源名稱
        let orderSource: String

        /// 換來源後的付款方式名稱
        let expectedPaymentMethod: String

        /// 換來源後的費用清單
        let expectedEntries: [OrderFeeEntry]
    }
}
