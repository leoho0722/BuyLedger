//
//  OrderSourceEditFormFeatureTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/11/18.
//

import ComposableArchitecture
import Foundation
import Testing

@testable import BuyLedger

/// `OrderSourceEditFormFeature` 的單元測試，涵蓋可選清單的規則、送出的整筆設定、比例以百分比輸入、名稱與撞名的確認框，以及捨棄確認
@MainActor
struct OrderSourceEditFormFeatureTests {

    // MARK: - Properties

    /// 訂單來源 Insta，沒有任何設定
    private let insta = OrderSourceInfo.fixture(name: "Insta")

    /// 訂單來源 Shop，自身費用 Alpha 5%，接受的付款方式 Card 底下有 Beta 2%
    private let shop = OrderSourceInfo.fixture(
        name: "Shop",
        fees: [
            FeeItemValue(feeItemName: "Alpha", value: Decimal.literal("0.05")),
        ],
        acceptedPaymentMethods: [
            AcceptedPaymentMethod(
                paymentMethodName: "Card",
                fees: [
                    FeeItemValue(feeItemName: "Beta", value: Decimal.literal("0.02")),
                ]
            ),
        ]
    )

    /// 合併確認框的標題、合併選項與取消按鈕
    private let mergeConfirmation = AlertState<OrderSourceEditFormFeature.Destination.Alert> {
        TextState("orders.lookup.label.orderSourceMergeTitle")
    } actions: {
        ButtonState(action: .merge) {
            TextState("orders.lookup.label.mergeConfirm")
        }
        ButtonState(role: .cancel) {
            TextState("common.action.cancel")
        }
    } message: {
        TextState("orders.lookup.message.orderSourceMergeNotice")
    }

    /// 捨棄確認框的標題、捨棄選項與繼續編輯按鈕
    private let discardConfirmation = AlertState<OrderSourceEditFormFeature.Destination.Alert> {
        TextState("orders.list.label.discardChanges")
    } actions: {
        ButtonState(role: .destructive, action: .discardChanges) {
            TextState("orders.list.label.discardChanges")
        }
        ButtonState(role: .cancel) {
            TextState("orders.list.label.keepEditing")
        }
    } message: {
        TextState("orders.lookup.message.itemHasUnsaved")
    }

    /// 驗證編輯訂單來源時，草稿的名稱、自身費用與接受的付款方式等於開啟時的值，且沒有未儲存的變更
    @Test
    func init_編輯訂單來源_草稿等於開啟時的值() {
        // Given
        let original = shop

        // When
        let state = OrderSourceEditFormFeature.State(original: original, catalog: catalog)

        // Then
        #expect(state.draftName == "Shop")
        #expect(
            state.draftFees
                == [OrderSourceFeeDraft(feeItemName: "Alpha", value: Decimal.literal("5"))]
        )
        #expect(
            state.draftAcceptedPaymentMethods == [
                AcceptedPaymentMethodDraft(
                    paymentMethodName: "Card",
                    fees: [OrderSourceFeeDraft(feeItemName: "Beta", value: Decimal.literal("2"))],
                    savedFees: [FeeItemValue(feeItemName: "Beta", value: Decimal.literal("0.02"))]
                ),
            ]
        )
        #expect(state.isDirty == false)
    }

    /// 驗證訂單來源自身費用的可選清單排除自身費用已有的與任一接受的付款方式已有的，只列目錄內既有的並依名稱排序
    @Test
    func orderSourceFeeOptions_已有自身與組合費用_排除已使用的項目() {
        // Given
        let state = OrderSourceEditFormFeature.State(original: shop, catalog: catalog)

        // When
        let names = state.orderSourceFeeOptions(current: nil).map(\.name)

        // Then
        #expect(names == ["Delta", "Gamma"])
    }

    /// 驗證編輯自身費用的一列時，該列原本的費用項目仍可選
    @Test
    func orderSourceFeeOptions_編輯中的那一列_仍包含它本身的費用項目() {
        // Given
        let state = OrderSourceEditFormFeature.State(original: shop, catalog: catalog)

        // When
        let names = state.orderSourceFeeOptions(current: "Alpha").map(\.name)

        // Then
        #expect(names == ["Alpha", "Delta", "Gamma"])
    }

    /// 驗證付款方式底下的可選清單排除自身費用已有的，以及同一個付款方式已有的
    @Test
    func paymentFeeOptions_已有自身與同組合費用_排除已使用的項目() {
        // Given
        let state = OrderSourceEditFormFeature.State(original: shop, catalog: catalog)

        // When
        let names = state.paymentFeeOptions(paymentMethodName: "Card", current: nil).map(\.name)

        // Then
        #expect(names == ["Delta", "Gamma"])
    }

    /// 驗證其他付款方式已有的費用項目，仍可出現在另一個付款方式底下
    @Test
    func paymentFeeOptions_其他付款方式已有的費用項目_仍可選() {
        // Given
        let state = OrderSourceEditFormFeature.State(original: shop, catalog: catalog)

        // When
        let names = state.paymentFeeOptions(paymentMethodName: "Wallet", current: nil).map(\.name)

        // Then
        #expect(names == ["Beta", "Delta", "Gamma"])
    }

    /// 驗證編輯付款方式底下的一列時，該列原本的費用項目仍可選
    @Test
    func paymentFeeOptions_編輯中的那一列_仍包含它本身的費用項目() {
        // Given
        let state = OrderSourceEditFormFeature.State(original: shop, catalog: catalog)

        // When
        let names = state.paymentFeeOptions(paymentMethodName: "Card", current: "Beta").map(\.name)

        // Then
        #expect(names == ["Beta", "Delta", "Gamma"])
    }

    /// 驗證付款方式的可選清單不列出已接受的付款方式，只列目錄內既有的並依名稱排序
    @Test
    func paymentMethodOptions_已有接受的付款方式_排除已接受的項目() {
        // Given
        let state = OrderSourceEditFormFeature.State(original: shop, catalog: catalog)

        // When
        let names = state.paymentMethodOptions(current: nil).map(\.name)

        // Then
        #expect(names == ["Cash", "Wallet"])
    }

    /// 驗證沒有任何設定時，自身費用的可選清單為目錄內全部的費用項目，並依名稱排序
    @Test
    func orderSourceFeeOptions_沒有任何設定_列出目錄內全部費用項目並依名稱排序() {
        // Given
        let state = OrderSourceEditFormFeature.State(original: insta, catalog: catalog)

        // When
        let names = state.orderSourceFeeOptions(current: nil).map(\.name)

        // Then
        #expect(names == ["Alpha", "Beta", "Delta", "Gamma"])
    }

    /// 驗證按下新增自身費用時，加入依名稱排序最前、尚未使用的費用項目，數值為該項目的預設值
    @Test
    func addOrderSourceFeeButtonTapped_還有可選的費用項目_加入排序最前的項目() async {
        // Given
        let store = TestStore(
            initialState: OrderSourceEditFormFeature.State(original: shop, catalog: catalog)
        ) {
            OrderSourceEditFormFeature()
        }

        // When
        await store.send(.view(.addOrderSourceFeeButtonTapped)) {
            $0.draftFees.append(
                OrderSourceFeeDraft(feeItemName: "Delta", value: Decimal.literal("15"))
            )
        }

        // Then
        await store.finish()
    }

    /// 驗證移除自身費用的一列後，只剩下其餘的費用
    @Test
    func removeOrderSourceFeeButtonTapped_指定自身費用_只保留其餘費用() async {
        // Given
        let store = TestStore(
            initialState: OrderSourceEditFormFeature.State(original: shop, catalog: catalog)
        ) {
            OrderSourceEditFormFeature()
        }

        // When
        await store.send(.view(.removeOrderSourceFeeButtonTapped(feeItemName: "Alpha"))) {
            $0.draftFees = []
        }

        // Then
        await store.finish()
    }

    /// 驗證改選自身費用的費用項目時，該列換成新項目的預設值
    @Test
    func orderSourceFeeItemSelected_改選費用項目_換成新項目的預設值() async {
        // Given
        let store = TestStore(
            initialState: OrderSourceEditFormFeature.State(original: shop, catalog: catalog)
        ) {
            OrderSourceEditFormFeature()
        }

        // When
        await store.send(.view(.orderSourceFeeItemSelected(previous: "Alpha", selected: "Gamma"))) {
            $0.draftFees = [
                OrderSourceFeeDraft(feeItemName: "Gamma", value: Decimal.literal("30")),
            ]
        }

        // Then
        await store.finish()
    }

    /// 驗證按下新增付款方式時，加入依名稱排序最前、尚未接受的付款方式，且沒有任何費用
    @Test
    func addAcceptedPaymentMethodButtonTapped_還有可選的付款方式_加入排序最前的付款方式() async {
        // Given
        let store = TestStore(
            initialState: OrderSourceEditFormFeature.State(original: shop, catalog: catalog)
        ) {
            OrderSourceEditFormFeature()
        }

        // When
        await store.send(.view(.addAcceptedPaymentMethodButtonTapped)) {
            $0.draftAcceptedPaymentMethods.append(
                AcceptedPaymentMethodDraft(paymentMethodName: "Cash", fees: [], savedFees: [])
            )
        }

        // Then
        await store.finish()
    }

    /// 驗證移除接受的付款方式後，該付款方式與它底下的費用一併消失
    @Test
    func removeAcceptedPaymentMethodButtonTapped_指定付款方式_移除該方式與費用() async {
        // Given
        let store = TestStore(
            initialState: OrderSourceEditFormFeature.State(original: shop, catalog: catalog)
        ) {
            OrderSourceEditFormFeature()
        }

        // When
        await store.send(
            .view(.removeAcceptedPaymentMethodButtonTapped(paymentMethodName: "Card"))
        ) {
            $0.draftAcceptedPaymentMethods = []
        }

        // Then
        await store.finish()
    }

    /// 驗證改選接受的付款方式時，改選後的付款方式保留原本底下的費用
    @Test
    func acceptedPaymentMethodSelected_改選付款方式_保留原本底下的費用() async {
        // Given
        let store = TestStore(
            initialState: OrderSourceEditFormFeature.State(original: shop, catalog: catalog)
        ) {
            OrderSourceEditFormFeature()
        }

        // When
        await store.send(
            .view(.acceptedPaymentMethodSelected(previous: "Card", selected: "Wallet"))
        ) {
            $0.draftAcceptedPaymentMethods = [
                AcceptedPaymentMethodDraft(
                    paymentMethodName: "Wallet",
                    fees: [OrderSourceFeeDraft(feeItemName: "Beta", value: Decimal.literal("2"))],
                    savedFees: [FeeItemValue(feeItemName: "Beta", value: Decimal.literal("0.02"))]
                ),
            ]
        }

        // Then
        await store.finish()
    }

    /// 驗證在付款方式底下新增費用時，加入排序最前、同一付款方式與自身費用都還沒有的費用項目
    @Test
    func addPaymentFeeButtonTapped_還有可選的費用項目_在付款方式底下加入排序最前的項目() async {
        // Given
        let store = TestStore(
            initialState: OrderSourceEditFormFeature.State(original: shop, catalog: catalog)
        ) {
            OrderSourceEditFormFeature()
        }

        // When
        await store.send(.view(.addPaymentFeeButtonTapped(paymentMethodName: "Card"))) {
            $0.draftAcceptedPaymentMethods = [
                AcceptedPaymentMethodDraft(
                    paymentMethodName: "Card",
                    fees: [
                        OrderSourceFeeDraft(feeItemName: "Beta", value: Decimal.literal("2")),
                        OrderSourceFeeDraft(feeItemName: "Delta", value: Decimal.literal("15")),
                    ],
                    savedFees: [FeeItemValue(feeItemName: "Beta", value: Decimal.literal("0.02"))]
                ),
            ]
        }

        // Then
        await store.finish()
    }

    /// 驗證移除付款方式底下的一列費用後，該列消失且付款方式本身保留
    @Test
    func removePaymentFeeButtonTapped_指定付款方式底下的費用_移除費用並保留付款方式() async {
        // Given
        let store = TestStore(
            initialState: OrderSourceEditFormFeature.State(original: shop, catalog: catalog)
        ) {
            OrderSourceEditFormFeature()
        }

        // When
        await store.send(
            .view(.removePaymentFeeButtonTapped(paymentMethodName: "Card", feeItemName: "Beta"))
        ) {
            $0.draftAcceptedPaymentMethods = [
                AcceptedPaymentMethodDraft(
                    paymentMethodName: "Card",
                    fees: [],
                    savedFees: [FeeItemValue(feeItemName: "Beta", value: Decimal.literal("0.02"))]
                ),
            ]
        }

        // Then
        await store.finish()
    }

    /// 驗證改選付款方式底下的費用項目時，該列換成新項目的預設值
    @Test
    func paymentFeeItemSelected_改選付款方式底下的費用項目_換成新項目的預設值() async {
        // Given
        let store = TestStore(
            initialState: OrderSourceEditFormFeature.State(original: shop, catalog: catalog)
        ) {
            OrderSourceEditFormFeature()
        }

        // When
        await store.send(
            .view(
                .paymentFeeItemSelected(
                    paymentMethodName: "Card",
                    previous: "Beta",
                    selected: "Gamma"
                )
            )
        ) {
            $0.draftAcceptedPaymentMethods = [
                AcceptedPaymentMethodDraft(
                    paymentMethodName: "Card",
                    fees: [OrderSourceFeeDraft(feeItemName: "Gamma", value: Decimal.literal("30"))],
                    savedFees: [FeeItemValue(feeItemName: "Beta", value: Decimal.literal("0.02"))]
                ),
            ]
        }

        // Then
        await store.finish()
    }

    /// 驗證輸入付款方式底下費用的百分比時，草稿保留輸入的百分比數值
    @Test
    func paymentFeeValueChanged_輸入百分比_草稿保留百分比數值() async {
        // Given
        let store = TestStore(
            initialState: OrderSourceEditFormFeature.State(original: shop, catalog: catalog)
        ) {
            OrderSourceEditFormFeature()
        }

        // When
        await store.send(
            .view(
                .paymentFeeValueChanged(
                    paymentMethodName: "Card",
                    feeItemName: "Beta",
                    value: Decimal.literal("3")
                )
            )
        ) {
            $0.draftAcceptedPaymentMethods = [
                AcceptedPaymentMethodDraft(
                    paymentMethodName: "Card",
                    fees: [OrderSourceFeeDraft(feeItemName: "Beta", value: Decimal.literal("3"))],
                    savedFees: [FeeItemValue(feeItemName: "Beta", value: Decimal.literal("0.02"))]
                ),
            ]
        }

        // Then
        await store.finish()
    }

    /// 驗證固定金額的費用在草稿與送出的整筆設定中都是原值，不乘除 100
    @Test
    func init_固定金額費用_草稿與送出的數值都是原值() {
        // Given
        let original = OrderSourceInfo.fixture(
            name: "Fixed",
            fees: [FeeItemValue(feeItemName: "Gamma", value: Decimal.literal("30"))]
        )

        // When
        let state = OrderSourceEditFormFeature.State(original: original, catalog: catalog)

        // Then
        #expect(
            state.draftFees
                == [OrderSourceFeeDraft(feeItemName: "Gamma", value: Decimal.literal("30"))]
        )
        #expect(
            state.candidate.fees
                == [FeeItemValue(feeItemName: "Gamma", value: Decimal.literal("30"))]
        )
    }

    /// 驗證自身費用與付款方式用到同一費用項目時，預檢留在表單並顯示設定錯誤，不送出任何結果
    @Test
    func saveButtonTapped_自身費用與付款方式用到同一費用項目_留在表單顯示設定錯誤() async {
        // Given
        var initial = OrderSourceEditFormFeature.State(original: insta, catalog: catalog)
        initial.draftFees = [OrderSourceFeeDraft(feeItemName: "Beta", value: Decimal.literal("2"))]
        initial.draftAcceptedPaymentMethods = [
            AcceptedPaymentMethodDraft(
                paymentMethodName: "Card",
                fees: [OrderSourceFeeDraft(feeItemName: "Beta", value: Decimal.literal("2"))],
                savedFees: []
            ),
        ]
        let store = TestStore(initialState: initial) {
            OrderSourceEditFormFeature()
        }

        // When
        await store.send(.view(.saveButtonTapped)) {
            $0.problem = .invalidConfiguration(
                .feeItemOnSourceAndPaymentMethod(feeItemName: "Beta")
            )
        }

        // Then
        await store.finish()
    }

    /// 驗證改名且新名稱沒有撞名時，按下儲存直接送出改名後的設定，不呈現合併確認
    @Test
    func saveButtonTapped_改名不撞名_直接送出不呈現合併確認() async {
        // Given
        var initial = OrderSourceEditFormFeature.State(original: shop, catalog: catalog)
        initial.draftName = "Shop2"
        let store = TestStore(initialState: initial) {
            OrderSourceEditFormFeature()
        }

        // When
        await store.send(.view(.saveButtonTapped))

        // Then
        await store.receive(
            \.delegate,
            .saved(
                OrderSourceEditSubmission(
                    originalName: "Shop",
                    edited: OrderSourceInfo(
                        name: "Shop2",
                        fees: [
                            FeeItemValue(feeItemName: "Alpha", value: Decimal.literal("0.05")),
                        ],
                        acceptedPaymentMethods: [
                            AcceptedPaymentMethod(
                                paymentMethodName: "Card",
                                fees: [
                                    FeeItemValue(
                                        feeItemName: "Beta",
                                        value: Decimal.literal("0.02")
                                    ),
                                ]
                            ),
                        ]
                    ),
                    collision: .refuse
                )
            )
        )
    }

    /// 驗證修改欄位後，上次送出被擋下的錯誤隨之清除
    @Test
    func binding_修改有送出錯誤的欄位_清除上次的錯誤() async {
        // Given
        var initial = OrderSourceEditFormFeature.State(original: insta, catalog: catalog)
        initial.draftName = ""
        initial.problem = .emptyName
        let store = TestStore(initialState: initial) {
            OrderSourceEditFormFeature()
        }

        // When
        await store.send(\.binding.draftName, "Insta2") {
            $0.draftName = "Insta2"
            $0.problem = nil
        }

        // Then
        await store.finish()
    }

    /// 驗證列操作後，上次送出被擋下的錯誤隨之清除
    @Test
    func removeOrderSourceFeeButtonTapped_有上次的送出錯誤_移除費用並清除錯誤() async {
        // Given
        var initial = OrderSourceEditFormFeature.State(original: shop, catalog: catalog)
        initial.problem = .emptyName
        let store = TestStore(initialState: initial) {
            OrderSourceEditFormFeature()
        }

        // When
        await store.send(.view(.removeOrderSourceFeeButtonTapped(feeItemName: "Alpha"))) {
            $0.draftFees = []
            $0.problem = nil
        }

        // Then
        await store.finish()
    }

    // spectra-scenario: lookup-management / Configure a platform fee and an accepted payment method
    /// 驗證新增自身費用 Alpha 5% 與接受的付款方式 Card 底下的 Beta 2% 後按下儲存，送出的設定以小數保存
    @Test
    func saveButtonTapped_配置自身費用與接受的付款方式_送出整筆設定() async {
        // Given
        var initial = OrderSourceEditFormFeature.State(original: insta, catalog: catalog)
        initial.draftFees = [OrderSourceFeeDraft(feeItemName: "Alpha", value: Decimal.literal("5"))]
        initial.draftAcceptedPaymentMethods = [
            AcceptedPaymentMethodDraft(
                paymentMethodName: "Card",
                fees: [OrderSourceFeeDraft(feeItemName: "Beta", value: Decimal.literal("2"))],
                savedFees: []
            ),
        ]
        let store = TestStore(initialState: initial) {
            OrderSourceEditFormFeature()
        }

        // When
        await store.send(.view(.saveButtonTapped))

        // Then
        await store.receive(
            \.delegate,
            .saved(
                OrderSourceEditSubmission(
                    originalName: "Insta",
                    edited: OrderSourceInfo(
                        name: "Insta",
                        fees: [
                            FeeItemValue(feeItemName: "Alpha", value: Decimal.literal("0.05")),
                        ],
                        acceptedPaymentMethods: [
                            AcceptedPaymentMethod(
                                paymentMethodName: "Card",
                                fees: [
                                    FeeItemValue(
                                        feeItemName: "Beta",
                                        value: Decimal.literal("0.02")
                                    ),
                                ]
                            ),
                        ]
                    ),
                    collision: .refuse
                )
            )
        )
    }

    // spectra-scenario: lookup-management / Each accepted payment method carries its own value of the same fee item
    /// 驗證同一個費用項目在兩個付款方式底下各自保存自己的數值，送出時互不影響
    @Test
    func saveButtonTapped_同一費用項目在不同付款方式各自保存數值_送出各自的數值() async {
        // Given
        var initial = OrderSourceEditFormFeature.State(original: insta, catalog: catalog)
        initial.draftAcceptedPaymentMethods = [
            AcceptedPaymentMethodDraft(
                paymentMethodName: "Card",
                fees: [OrderSourceFeeDraft(feeItemName: "Beta", value: Decimal.literal("2"))],
                savedFees: []
            ),
            AcceptedPaymentMethodDraft(
                paymentMethodName: "Wallet",
                fees: [OrderSourceFeeDraft(feeItemName: "Beta", value: Decimal.literal("1"))],
                savedFees: []
            ),
        ]
        let store = TestStore(initialState: initial) {
            OrderSourceEditFormFeature()
        }

        // When
        await store.send(.view(.saveButtonTapped))

        // Then
        await store.receive(
            \.delegate,
            .saved(
                OrderSourceEditSubmission(
                    originalName: "Insta",
                    edited: OrderSourceInfo(
                        name: "Insta",
                        fees: [],
                        acceptedPaymentMethods: [
                            AcceptedPaymentMethod(
                                paymentMethodName: "Card",
                                fees: [
                                    FeeItemValue(
                                        feeItemName: "Beta",
                                        value: Decimal.literal("0.02")
                                    ),
                                ]
                            ),
                            AcceptedPaymentMethod(
                                paymentMethodName: "Wallet",
                                fees: [
                                    FeeItemValue(
                                        feeItemName: "Beta",
                                        value: Decimal.literal("0.01")
                                    ),
                                ]
                            ),
                        ]
                    ),
                    collision: .refuse
                )
            )
        )
    }

    /// 驗證自身費用的比例改為 6% 後按下儲存，送出的數值為小數 0.06，名稱與其他設定不變
    @Test
    func saveButtonTapped_自身費用的百分比草稿_送出時存為小數() async {
        // Given
        var initialState = OrderSourceEditFormFeature.State(original: shop, catalog: catalog)
        initialState.draftFees = [
            OrderSourceFeeDraft(feeItemName: "Alpha", value: Decimal.literal("6")),
        ]
        let store = TestStore(initialState: initialState) {
            OrderSourceEditFormFeature()
        }

        // When
        await store.send(.view(.saveButtonTapped))

        // Then
        await store.receive(
            \.delegate,
            .saved(
                OrderSourceEditSubmission(
                    originalName: "Shop",
                    edited: OrderSourceInfo(
                        name: "Shop",
                        fees: [
                            FeeItemValue(feeItemName: "Alpha", value: Decimal.literal("0.06")),
                        ],
                        acceptedPaymentMethods: [
                            AcceptedPaymentMethod(
                                paymentMethodName: "Card",
                                fees: [
                                    FeeItemValue(
                                        feeItemName: "Beta",
                                        value: Decimal.literal("0.02")
                                    ),
                                ]
                            ),
                        ]
                    ),
                    collision: .refuse
                )
            )
        )
    }

    // spectra-scenario: lookup-management / A rate with three percentage decimals
    // spectra-scenario: lookup-management / A fixed amount keeps its decimals
    /// 驗證自身費用與付款方式底下的比例都捨入到百分比兩位，3.666 存為 0.0367，固定金額原樣存下
    @Test
    func candidate_比例超過兩位小數_捨入到百分比兩位() {
        // Given
        var state = OrderSourceEditFormFeature.State(original: insta, catalog: catalog)

        // When
        state.draftFees = [
            OrderSourceFeeDraft(feeItemName: "Alpha", value: Decimal.literal("3.666")),
            OrderSourceFeeDraft(feeItemName: "Gamma", value: Decimal.literal("30.555")),
        ]
        state.draftAcceptedPaymentMethods = [
            AcceptedPaymentMethodDraft(
                paymentMethodName: "Card",
                fees: [OrderSourceFeeDraft(feeItemName: "Beta", value: Decimal.literal("3.666"))],
                savedFees: []
            ),
        ]

        // Then
        #expect(
            state.candidate.fees == [
                FeeItemValue(feeItemName: "Alpha", value: Decimal.literal("0.0367")),
                FeeItemValue(feeItemName: "Gamma", value: Decimal.literal("30.555")),
            ]
        )
        #expect(
            state.candidate.acceptedPaymentMethods.flatMap(\.fees) == [
                FeeItemValue(feeItemName: "Beta", value: Decimal.literal("0.0367")),
            ]
        )
    }

    // spectra-scenario: lookup-management / A rate stored earlier is not rewritten
    /// 驗證既有的長小數費率沒有改動時維持原值，開啟表單不算有未儲存的變更，只有改動的那一筆才捨入
    @Test
    func candidate_既有費率超過兩位小數_沒有改動時維持原值() {
        // Given
        let original = OrderSourceInfo.fixture(
            name: "Shop",
            fees: [
                FeeItemValue(feeItemName: "Alpha", value: Decimal.literal("0.03666")),
            ],
            acceptedPaymentMethods: [
                AcceptedPaymentMethod(
                    paymentMethodName: "Card",
                    fees: [
                        FeeItemValue(feeItemName: "Beta", value: Decimal.literal("0.01234")),
                    ]
                ),
            ]
        )
        var state = OrderSourceEditFormFeature.State(original: original, catalog: catalog)
        let wasDirtyBeforeEditing = state.isDirty

        // When
        state.draftFees = [
            OrderSourceFeeDraft(feeItemName: "Alpha", value: Decimal.literal("3.777")),
        ]

        // Then
        #expect(wasDirtyBeforeEditing == false)
        #expect(state.candidate.fees.map(\.value) == [Decimal.literal("0.0378")])
        #expect(
            state.candidate.acceptedPaymentMethods.flatMap(\.fees).map(\.value)
                == [Decimal.literal("0.01234")]
        )
    }

    // spectra-scenario: lookup-management / Changing the payment method keeps the rates under it
    /// 驗證只改選付款方式時，底下沒有改動的長小數費率維持原值，不因付款方式的名稱不同而捨入
    @Test
    func acceptedPaymentMethodSelected_底下的費率超過兩位小數_維持原值() async {
        // Given
        let original = OrderSourceInfo.fixture(
            name: "Shop",
            acceptedPaymentMethods: [
                AcceptedPaymentMethod(
                    paymentMethodName: "Card",
                    fees: [
                        FeeItemValue(feeItemName: "Beta", value: Decimal.literal("0.03666")),
                    ]
                ),
            ]
        )
        let store = TestStore(
            initialState: OrderSourceEditFormFeature.State(original: original, catalog: catalog)
        ) {
            OrderSourceEditFormFeature()
        }

        // When
        await store.send(
            .view(.acceptedPaymentMethodSelected(previous: "Card", selected: "Wallet"))
        ) {
            $0.draftAcceptedPaymentMethods = [
                AcceptedPaymentMethodDraft(
                    paymentMethodName: "Wallet",
                    fees: [
                        OrderSourceFeeDraft(feeItemName: "Beta", value: Decimal.literal("3.666")),
                    ],
                    savedFees: [
                        FeeItemValue(feeItemName: "Beta", value: Decimal.literal("0.03666")),
                    ]
                ),
            ]
        }

        // Then
        #expect(
            store.state.candidate.acceptedPaymentMethods == [
                AcceptedPaymentMethod(
                    paymentMethodName: "Wallet",
                    fees: [
                        FeeItemValue(feeItemName: "Beta", value: Decimal.literal("0.03666")),
                    ]
                ),
            ]
        )
    }

    /// 驗證名稱只有空白時按下儲存，表單保留並顯示名稱錯誤，不送出任何結果
    @Test
    func saveButtonTapped_名稱只有空白_留在表單並顯示名稱錯誤() async {
        // Given
        var initial = OrderSourceEditFormFeature.State(original: insta, catalog: catalog)
        initial.draftName = "   "
        let store = TestStore(initialState: initial) {
            OrderSourceEditFormFeature()
        }

        // When
        await store.send(.view(.saveButtonTapped)) {
            $0.problem = .emptyName
        }

        // Then
        #expect(store.state.problem == .emptyName)
    }

    /// 驗證改名成與既有的訂單來源相同的名稱時，按下儲存後呈現單一合併確認框，說明名稱已存在並提供合併與取消
    @Test
    func saveButtonTapped_改名撞名_呈現單一合併確認框() async {
        // Given
        var initial = OrderSourceEditFormFeature.State(original: shop, catalog: catalog)
        initial.draftName = "Insta"
        let store = TestStore(initialState: initial) {
            OrderSourceEditFormFeature()
        }

        // When
        await store.send(.view(.saveButtonTapped)) {
            $0.destination = .alert(mergeConfirmation)
        }

        // Then
        #expect(store.state.destination?.alert == mergeConfirmation)
    }

    // spectra-scenario: lookup-management / Merging order sources takes the union
    /// 驗證合併確認框選擇合併，確認框關閉並以合併的撞名處理送出整份設定
    @Test
    func destination_選擇合併_送出合併的撞名處理() async {
        // Given
        var initial = OrderSourceEditFormFeature.State(original: shop, catalog: catalog)
        initial.draftName = "Insta"
        initial.destination = .alert(mergeConfirmation)
        let store = TestStore(initialState: initial) {
            OrderSourceEditFormFeature()
        }

        // When
        await store.send(.destination(.presented(.alert(.merge)))) {
            $0.destination = nil
        }

        // Then
        await store.receive(
            \.delegate,
            .saved(
                OrderSourceEditSubmission(
                    originalName: "Shop",
                    edited: OrderSourceInfo(
                        name: "Insta",
                        fees: [
                            FeeItemValue(feeItemName: "Alpha", value: Decimal.literal("0.05")),
                        ],
                        acceptedPaymentMethods: [
                            AcceptedPaymentMethod(
                                paymentMethodName: "Card",
                                fees: [
                                    FeeItemValue(
                                        feeItemName: "Beta",
                                        value: Decimal.literal("0.02")
                                    ),
                                ]
                            ),
                        ]
                    ),
                    collision: .merge
                )
            )
        )
    }

    // spectra-scenario: lookup-management / Declining the merge changes nothing
    /// 驗證合併確認框選擇取消，確認框關閉、表單保留，且不送出任何結果
    @Test
    func destination_選擇取消_留在表單且不送出() async {
        // Given
        var initial = OrderSourceEditFormFeature.State(original: shop, catalog: catalog)
        initial.draftName = "Insta"
        initial.destination = .alert(mergeConfirmation)
        let store = TestStore(initialState: initial) {
            OrderSourceEditFormFeature()
        }

        // When
        await store.send(.destination(.dismiss)) {
            $0.destination = nil
        }

        // Then
        #expect(store.state.draftName == "Insta")
    }

    /// 驗證有未儲存的變更時按下取消，呈現捨棄或繼續編輯的確認框
    @Test
    func cancelButtonTapped_有未儲存的變更_呈現捨棄確認() async {
        // Given
        var initial = OrderSourceEditFormFeature.State(original: shop, catalog: catalog)
        initial.draftName = "Shop2"
        let store = TestStore(initialState: initial) {
            OrderSourceEditFormFeature()
        }

        // When
        await store.send(.view(.cancelButtonTapped)) {
            $0.destination = .alert(discardConfirmation)
        }

        // Then
        #expect(store.state.destination?.alert == discardConfirmation)
    }

    /// 驗證沒有未儲存的變更時按下取消，表單直接關閉
    @Test
    func cancelButtonTapped_沒有未儲存的變更_關閉表單() async {
        // Given
        let isDismissed = LockIsolated(false)
        let initialState = OrderSourceEditFormFeature.State(original: shop, catalog: catalog)
        let store = TestStore(initialState: initialState) {
            OrderSourceEditFormFeature()
        } withDependencies: {
            $0.dismiss = DismissEffect {
                isDismissed.setValue(true)
            }
        }

        // When
        await store.send(.view(.cancelButtonTapped))

        // Then
        await store.finish()
        #expect(isDismissed.value)
    }

    /// 驗證捨棄確認選擇捨棄變更後，確認框關閉並關閉表單
    @Test
    func destination_確認捨棄變更_關閉表單() async {
        // Given
        let isDismissed = LockIsolated(false)
        var initial = OrderSourceEditFormFeature.State(original: shop, catalog: catalog)
        initial.draftName = "Shop2"
        initial.destination = .alert(discardConfirmation)
        let store = TestStore(initialState: initial) {
            OrderSourceEditFormFeature()
        } withDependencies: {
            $0.dismiss = DismissEffect {
                isDismissed.setValue(true)
            }
        }

        // When
        await store.send(.destination(.presented(.alert(.discardChanges)))) {
            $0.destination = nil
        }

        // Then
        await store.finish()
        #expect(isDismissed.value)
    }
}

// MARK: - Private Method

private extension OrderSourceEditFormFeatureTests {

    /// 主檔目錄：兩個訂單來源、三個付款方式與四個費用項目，費用項目刻意不依名稱排列
    var catalog: LookupCatalog {
        LookupCatalog(
            orderSourceInfos: [shop, insta],
            paymentMethods: [
                PaymentMethodInfo(name: "Card", flags: .none),
                PaymentMethodInfo(name: "Wallet", flags: .none),
                PaymentMethodInfo(name: "Cash", flags: .none),
            ],
            feeItems: [
                FeeItemInfo.fixture(
                    name: "Gamma",
                    calculation: .fixedAmount,
                    defaultValue: Decimal.literal("30")
                ),
                FeeItemInfo.fixture(
                    name: "Alpha",
                    calculation: .rate,
                    defaultValue: Decimal.literal("0.05")
                ),
                FeeItemInfo.fixture(
                    name: "Delta",
                    calculation: .fixedAmount,
                    defaultValue: Decimal.literal("15")
                ),
                FeeItemInfo.fixture(
                    name: "Beta",
                    calculation: .rate,
                    defaultValue: Decimal.literal("0.02")
                ),
            ]
        )
    }
}
