//
//  QuoteFeatureFeeEntriesTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/15.
//

import ComposableArchitecture
import Foundation
import Testing

@testable import BuyLedger

/// `QuoteFeature` 費用清單的單元測試，以 TestStore 逐步驗證訂單來源、付款方式與費用編輯對費用清單與建議售價的影響
@MainActor
struct QuoteFeatureFeeEntriesTests {

    // MARK: - Properties

    /// 測試用的主檔目錄：蝦皮、官網與面交三個訂單來源，以及平台手續費、金流手續費與包材費三個費用項目
    private let catalog = LookupCatalog(
        orderSourceInfos: [
            .fixture(
                name: "蝦皮",
                fees: [FeeItemValue(feeItemName: "平台手續費", value: Decimal.literal("0.05"))],
                acceptedPaymentMethods: [
                    AcceptedPaymentMethod(
                        paymentMethodName: "信用卡",
                        fees: [
                            FeeItemValue(feeItemName: "金流手續費", value: Decimal.literal("0.02")),
                        ]
                    ),
                ]
            ),
            .fixture(
                name: "官網",
                acceptedPaymentMethods: [
                    AcceptedPaymentMethod(
                        paymentMethodName: "信用卡",
                        fees: [
                            FeeItemValue(feeItemName: "金流手續費", value: Decimal.literal("0.03")),
                        ]
                    ),
                ]
            ),
            .fixture(name: "面交"),
        ],
        feeItems: [
            .fixture(name: "平台手續費"),
            .fixture(name: "金流手續費"),
            .fixture(name: "包材費", calculation: .fixedAmount, defaultValue: 30),
        ]
    )

    /// 蝦皮搭信用卡的費用清單：與來源無關的包材費、蝦皮的平台手續費 5%、信用卡組合的金流手續費 2%
    private let shopeeCreditCardEntries: [OrderFeeEntry] = [
        .fixture(name: "包材費", calculation: .fixedAmount, value: 30),
        .fixture(name: "平台手續費", value: Decimal.literal("0.05"), origin: .orderSource),
        .fixture(name: "金流手續費", value: Decimal.literal("0.02"), origin: .paymentMethod),
    ]

    /// 使用者改過的蝦皮搭信用卡費用清單：平台手續費改成 6%、刪掉金流手續費，與來源無關的包材費維持不變
    private let editedShopeeCreditCardEntries: [OrderFeeEntry] = [
        .fixture(name: "包材費", calculation: .fixedAmount, value: 30),
        .fixture(name: "平台手續費", value: Decimal.literal("0.06"), origin: .orderSource),
    ]

    // spectra-scenario: quote-pricing-formula / Selecting a source and payment method brings in their fees
    /// 驗證已選蝦皮時選信用卡，費用清單含蝦皮的平台手續費 5% 與信用卡組合的金流手續費 2%，建議售價扣除這兩筆比例
    @Test
    func paymentMethodSelected_已選訂單來源_帶入來源與付款方式的費用() async {
        await LookupCatalog.withIsolatedStorage {
            // Given
            @Shared(.lookupCatalog) var sharedCatalog: LookupCatalog
            $sharedCatalog.withLock {
                $0 = catalog
            }
            let store = TestStore(
                initialState: QuoteFeature.State(
                    rateSource: QuoteRateFeature.State(fromCurrency: .twd),
                    itemPrice: 1_000,
                    targetMarginPercent: 30,
                    orderSource: "蝦皮",
                    feeEntries: [
                        .fixture(
                            name: "平台手續費",
                            value: Decimal.literal("0.05"),
                            origin: .orderSource
                        ),
                    ]
                )
            ) {
                QuoteFeature()
            }

            // When
            await store.send(.view(.paymentMethodSelected("信用卡"))) {
                $0.paymentMethod = "信用卡"
                $0.feeEntries = [
                    .fixture(name: "平台手續費", value: Decimal.literal("0.05"), origin: .orderSource),
                    .fixture(name: "金流手續費", value: Decimal.literal("0.02"), origin: .paymentMethod),
                ]
            }

            // Then
            #expect(store.state.suggestedTWD == 1_590)
        }
    }

    // spectra-scenario: quote-pricing-formula / The payment method waits for the order source
    /// 驗證尚未選訂單來源時選付款方式不處理，付款方式與費用清單都維持原樣
    @Test
    func paymentMethodSelected_尚未選訂單來源_狀態不變() async {
        await LookupCatalog.withIsolatedStorage {
            // Given
            @Shared(.lookupCatalog) var sharedCatalog: LookupCatalog
            $sharedCatalog.withLock {
                $0 = catalog
            }
            let store = TestStore(initialState: QuoteFeature.State(feeEntries: [])) {
                QuoteFeature()
            }

            // When
            await store.send(.view(.paymentMethodSelected("信用卡")))

            // Then
            #expect(store.state.paymentMethod == "")
            #expect(store.state.feeEntries == [])
        }
    }

    /// 驗證換訂單來源時，原付款方式仍被新來源接受，付款方式保留並換成新組合的金流手續費，與來源無關的包材費維持不變
    @Test
    func orderSourceSelected_付款方式仍被新來源接受_保留付款方式並換上新組合費用() async {
        await LookupCatalog.withIsolatedStorage {
            // Given
            @Shared(.lookupCatalog) var sharedCatalog: LookupCatalog
            $sharedCatalog.withLock {
                $0 = catalog
            }
            let store = TestStore(
                initialState: QuoteFeature.State(
                    orderSource: "蝦皮",
                    paymentMethod: "信用卡",
                    feeEntries: shopeeCreditCardEntries
                )
            ) {
                QuoteFeature()
            }

            // When
            await store.send(.view(.orderSourceSelected("官網"))) {
                $0.orderSource = "官網"
                $0.feeEntries = [
                    .fixture(name: "包材費", calculation: .fixedAmount, value: 30),
                    .fixture(name: "金流手續費", value: Decimal.literal("0.03"), origin: .paymentMethod),
                ]
            }

            // Then
            #expect(store.state.paymentMethod == "信用卡")
        }
    }

    /// 驗證換訂單來源時，原付款方式不被新來源接受，付款方式清空並移除付款方式帶入的費用，與來源無關的包材費維持不變
    @Test
    func orderSourceSelected_付款方式不被新來源接受_清空付款方式並移除其費用() async {
        await LookupCatalog.withIsolatedStorage {
            // Given
            @Shared(.lookupCatalog) var sharedCatalog: LookupCatalog
            $sharedCatalog.withLock {
                $0 = catalog
            }
            let store = TestStore(
                initialState: QuoteFeature.State(
                    orderSource: "蝦皮",
                    paymentMethod: "信用卡",
                    feeEntries: shopeeCreditCardEntries
                )
            ) {
                QuoteFeature()
            }

            // When
            await store.send(.view(.orderSourceSelected("面交"))) {
                $0.orderSource = "面交"
                $0.paymentMethod = ""
                $0.feeEntries = [
                    .fixture(name: "包材費", calculation: .fixedAmount, value: 30),
                ]
            }

            // Then
            #expect(store.state.paymentMethod == "")
        }
    }

    /// 驗證再選目前已選的訂單來源時不重新帶入主檔費用，使用者改過的費用清單與付款方式維持原樣，選擇器關閉
    @Test
    func orderSourceSelected_選到目前已選的訂單來源_保留改過的費用與付款方式並關閉選擇器() async {
        await LookupCatalog.withIsolatedStorage {
            // Given
            @Shared(.lookupCatalog) var sharedCatalog: LookupCatalog
            $sharedCatalog.withLock {
                $0 = catalog
            }
            var initialState = QuoteFeature.State(
                orderSource: "蝦皮",
                paymentMethod: "信用卡",
                feeEntries: editedShopeeCreditCardEntries
            )
            initialState.destination = .orderSourcePicker
            let store = TestStore(initialState: initialState) {
                QuoteFeature()
            }

            // When
            await store.send(.view(.orderSourceSelected("蝦皮"))) {
                $0.destination = nil
            }

            // Then
            #expect(store.state.paymentMethod == "信用卡")
            #expect(store.state.feeEntries == editedShopeeCreditCardEntries)
            #expect(store.state.destination == nil)
        }
    }

    /// 驗證再選目前已選的付款方式時不重新帶入主檔費用，使用者改過的費用清單維持原樣，選擇器關閉
    @Test
    func paymentMethodSelected_選到目前已選的付款方式_保留改過的費用並關閉選擇器() async {
        await LookupCatalog.withIsolatedStorage {
            // Given
            @Shared(.lookupCatalog) var sharedCatalog: LookupCatalog
            $sharedCatalog.withLock {
                $0 = catalog
            }
            var initialState = QuoteFeature.State(
                orderSource: "蝦皮",
                paymentMethod: "信用卡",
                feeEntries: editedShopeeCreditCardEntries
            )
            initialState.destination = .paymentMethodPicker
            let store = TestStore(initialState: initialState) {
                QuoteFeature()
            }

            // When
            await store.send(.view(.paymentMethodSelected("信用卡"))) {
                $0.destination = nil
            }

            // Then
            #expect(store.state.feeEntries == editedShopeeCreditCardEntries)
            #expect(store.state.destination == nil)
        }
    }

    /// 驗證建立 State 時，由主檔帶入套用於新訂單的費用項目，數值取預設值、來源為其他，依名稱排序，未套用的項目不帶入
    @Test
    func init_主檔有自動帶入項目_依名稱排序帶入初始費用() async {
        await LookupCatalog.withIsolatedStorage {
            // Given
            @Shared(.lookupCatalog) var sharedCatalog: LookupCatalog
            $sharedCatalog.withLock {
                $0.feeItems = [
                    .fixture(
                        name: "金流手續費",
                        defaultValue: Decimal.literal("0.02"),
                        appliesToNewOrders: true
                    ),
                    .fixture(
                        name: "包材費",
                        calculation: .fixedAmount,
                        defaultValue: 30,
                        appliesToNewOrders: true
                    ),
                    .fixture(name: "平台手續費", defaultValue: Decimal.literal("0.05")),
                ]
            }

            // When
            let state = QuoteFeature.State()

            // Then
            #expect(
                state.feeEntries == [
                    .fixture(name: "包材費", calculation: .fixedAmount, value: 30),
                    .fixture(name: "金流手續費", value: Decimal.literal("0.02")),
                ]
            )
        }
    }

    /// 驗證建立 State 時傳入費用清單，就原樣使用，不再帶入主檔套用於新訂單的項目
    @Test
    func init_傳入費用清單_原樣使用而不帶入主檔項目() async {
        await LookupCatalog.withIsolatedStorage {
            // Given
            @Shared(.lookupCatalog) var sharedCatalog: LookupCatalog
            $sharedCatalog.withLock {
                $0.feeItems = [
                    .fixture(
                        name: "包材費",
                        calculation: .fixedAmount,
                        defaultValue: 30,
                        appliesToNewOrders: true
                    ),
                ]
            }
            let givenEntry = OrderFeeEntry.fixture(
                name: "平台手續費",
                value: Decimal.literal("0.05"),
                origin: .orderSource
            )

            // When
            let state = QuoteFeature.State(feeEntries: [givenEntry])

            // Then
            #expect(state.feeEntries == [givenEntry])
        }
    }

    /// 驗證比例費用以百分比輸入，捨入到百分比兩位小數後換成比例，並夾在 0% 至 100%
    ///
    /// - Parameter example: 輸入的百分比與預期儲存的比例
    @Test(arguments: [
        ValueEditExample(input: "4.567", expected: "0.0457"),
        ValueEditExample(input: "4.563", expected: "0.0456"),
        ValueEditExample(input: "150", expected: "1"),
        ValueEditExample(input: "-5", expected: "0"),
    ])
    func feeValueChanged_比例費用輸入百分比_捨入到兩位小數並夾在零到一(example: ValueEditExample) async {
        // Given
        let store = TestStore(
            initialState: QuoteFeature.State(feeEntries: [
                .fixture(name: "平台手續費", value: Decimal.literal("0.05"), origin: .orderSource),
            ])
        ) {
            QuoteFeature()
        }

        // When
        await store.send(
            .view(.feeValueChanged(name: "平台手續費", value: Decimal.literal(example.input)))
        ) {
            $0.feeEntries = [
                .fixture(
                    name: "平台手續費",
                    value: Decimal.literal(example.expected),
                    origin: .orderSource
                ),
            ]
        }

        // Then
        #expect(store.state.feeEntries.map(\.value) == [Decimal.literal(example.expected)])
    }

    /// 驗證固定金額以新台幣金額輸入，保留小數且夾到不小於零
    ///
    /// - Parameter example: 輸入的金額與預期儲存的金額
    @Test(arguments: [
        ValueEditExample(input: "80.5", expected: "80.5"),
        ValueEditExample(input: "-10", expected: "0"),
    ])
    func feeValueChanged_固定金額輸入金額_夾到不小於零(example: ValueEditExample) async {
        // Given
        let store = TestStore(
            initialState: QuoteFeature.State(feeEntries: [
                .fixture(name: "包材費", calculation: .fixedAmount, value: 30),
            ])
        ) {
            QuoteFeature()
        }

        // When
        await store.send(
            .view(.feeValueChanged(name: "包材費", value: Decimal.literal(example.input)))
        ) {
            $0.feeEntries = [
                .fixture(
                    name: "包材費",
                    calculation: .fixedAmount,
                    value: Decimal.literal(example.expected)
                ),
            ]
        }

        // Then
        #expect(store.state.feeEntries.map(\.value) == [Decimal.literal(example.expected)])
    }

    /// 驗證改數值的費用名稱不在費用清單時，費用清單維持原樣
    @Test
    func feeValueChanged_名稱不在費用清單_狀態不變() async {
        // Given
        let store = TestStore(
            initialState: QuoteFeature.State(feeEntries: [
                .fixture(name: "包材費", calculation: .fixedAmount, value: 30),
            ])
        ) {
            QuoteFeature()
        }

        // When
        await store.send(.view(.feeValueChanged(name: "不存在的費用", value: 10)))

        // Then
        #expect(
            store.state.feeEntries == [.fixture(name: "包材費", calculation: .fixedAmount, value: 30)]
        )
    }

    /// 驗證費用數值欄讀到的數值：比例費用為百分比，固定金額為原金額，名稱不在清單時為零
    @Test
    func feeInputValue_比例與固定金額費用_回傳百分比與金額() {
        // Given
        let state = QuoteFeature.State(feeEntries: [
            .fixture(name: "平台手續費", value: Decimal.literal("0.0275"), origin: .orderSource),
            .fixture(name: "包材費", calculation: .fixedAmount, value: 30),
        ])

        // When
        let values = ["平台手續費", "包材費", "不存在的費用"].map {
            state.feeInputValue(named: $0)
        }

        // Then
        #expect(values == [Decimal.literal("2.75"), 30, 0])
    }

    /// 驗證刪除指定名稱的費用後，費用清單只少了那一筆，其餘依原順序保留
    @Test
    func feeDeleteTapped_指定名稱_只移除該筆費用() async {
        // Given
        let store = TestStore(
            initialState: QuoteFeature.State(feeEntries: shopeeCreditCardEntries)
        ) {
            QuoteFeature()
        }

        // When
        await store.send(.view(.feeDeleteTapped("平台手續費"))) {
            $0.feeEntries = [
                .fixture(name: "包材費", calculation: .fixedAmount, value: 30),
                .fixture(name: "金流手續費", value: Decimal.literal("0.02"), origin: .paymentMethod),
            ]
        }

        // Then
        #expect(store.state.feeEntries.map(\.name) == ["包材費", "金流手續費"])
    }

    /// 驗證加入主檔中尚未在費用清單的費用項目時，數值取預設值、來源為其他，接在清單最後
    @Test
    func feeItemSelected_費用項目尚未加入_以預設值與其他來源加入() async {
        await LookupCatalog.withIsolatedStorage {
            // Given
            @Shared(.lookupCatalog) var sharedCatalog: LookupCatalog
            $sharedCatalog.withLock {
                $0 = catalog
            }
            let store = TestStore(
                initialState: QuoteFeature.State(feeEntries: [
                    .fixture(name: "平台手續費", value: Decimal.literal("0.05"), origin: .orderSource),
                ])
            ) {
                QuoteFeature()
            }

            // When
            await store.send(.view(.feeItemSelected("包材費"))) {
                $0.feeEntries = [
                    .fixture(name: "平台手續費", value: Decimal.literal("0.05"), origin: .orderSource),
                    .fixture(name: "包材費", calculation: .fixedAmount, value: 30),
                ]
            }

            // Then
            #expect(store.state.feeEntries.map(\.name) == ["平台手續費", "包材費"])
        }
    }

    /// 驗證選定的費用項目已在費用清單時不重複加入，既有那筆維持原樣
    @Test
    func feeItemSelected_費用項目已在清單_不重複加入() async {
        await LookupCatalog.withIsolatedStorage {
            // Given
            @Shared(.lookupCatalog) var sharedCatalog: LookupCatalog
            $sharedCatalog.withLock {
                $0 = catalog
            }
            let store = TestStore(
                initialState: QuoteFeature.State(feeEntries: [
                    .fixture(name: "包材費", calculation: .fixedAmount, value: 45),
                ])
            ) {
                QuoteFeature()
            }

            // When
            await store.send(.view(.feeItemSelected("包材費")))

            // Then
            #expect(
                store.state.feeEntries == [
                    .fixture(name: "包材費", calculation: .fixedAmount, value: 45),
                ]
            )
        }
    }

    /// 驗證選定的費用項目名稱不在主檔時，費用清單維持原樣
    @Test
    func feeItemSelected_名稱不在主檔_狀態不變() async {
        await LookupCatalog.withIsolatedStorage {
            // Given
            @Shared(.lookupCatalog) var sharedCatalog: LookupCatalog
            $sharedCatalog.withLock {
                $0 = catalog
            }
            let store = TestStore(initialState: QuoteFeature.State(feeEntries: [])) {
                QuoteFeature()
            }

            // When
            await store.send(.view(.feeItemSelected("不存在的費用")))

            // Then
            #expect(store.state.feeEntries == [])
        }
    }
}

// MARK: - Nested Types

extension QuoteFeatureFeeEntriesTests {

    /// 改費用數值的一列範例，輸入與預期儲存的數值都以字串記載
    struct ValueEditExample: Sendable {

        /// 使用者輸入的數值字串；比例費用是百分比，固定金額是新台幣金額
        let input: String

        /// 預期儲存的數值字串；比例費用是比例，固定金額是新台幣金額
        let expected: String
    }
}
