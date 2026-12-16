//
//  OrderEditFeaturePaymentMethodTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/10/9.
//

import ComposableArchitecture
import Foundation
import Testing

@testable import BuyLedger

/// `OrderEditFeature` 的單元測試，涵蓋無卡與匯款旗標、付款方式依訂單來源的選擇與帶入費用，以及清空付款方式後的存檔限制
struct OrderEditFeaturePaymentMethodTests {

    // MARK: - Properties

    /// 三種常用付款方式與對應旗標
    private let paymentMethodCatalog: [PaymentMethodInfo] = [
        PaymentMethodInfo(
            name: "信用卡",
            isCardless: false,
            isBankTransfer: false,
            isCashOnDelivery: false
        ),
        PaymentMethodInfo(
            name: "無卡存款",
            isCardless: true,
            isBankTransfer: false,
            isCashOnDelivery: false
        ),
        PaymentMethodInfo(
            name: "orders.edit.label.bankTransfer",
            isCardless: false,
            isBankTransfer: true,
            isCashOnDelivery: false
        ),
    ]

    /// 費用項目主檔：刷卡手續費套用於新訂單，其餘項目只由訂單來源、付款方式組合帶入，或手動加入
    private let feeItems: [FeeItemInfo] = [
        FeeItemInfo.fixture(
            name: "刷卡手續費",
            defaultValue: Decimal.literal("0.015"),
            appliesToNewOrders: true
        ),
        FeeItemInfo.fixture(name: "平台手續費"),
        FeeItemInfo.fixture(name: "金流手續費"),
        FeeItemInfo.fixture(name: "包材費", calculation: .fixedAmount),
    ]

    /// 訂單來源主檔：蝦皮接受信用卡與蝦皮錢包，官網接受信用卡但金流費率不同，IG 只接受銀行轉帳
    private let orderSourceInfos: [OrderSourceInfo] = [
        OrderSourceInfo.fixture(
            name: "蝦皮",
            fees: [FeeItemValue(feeItemName: "平台手續費", value: Decimal.literal("0.05"))],
            acceptedPaymentMethods: [
                AcceptedPaymentMethod(
                    paymentMethodName: "信用卡",
                    fees: [FeeItemValue(feeItemName: "金流手續費", value: Decimal.literal("0.02"))]
                ),
                AcceptedPaymentMethod(paymentMethodName: "蝦皮錢包", fees: []),
            ]
        ),
        OrderSourceInfo.fixture(
            name: "官網",
            acceptedPaymentMethods: [
                AcceptedPaymentMethod(
                    paymentMethodName: "信用卡",
                    fees: [FeeItemValue(feeItemName: "金流手續費", value: Decimal.literal("0.0275"))]
                ),
            ]
        ),
        OrderSourceInfo.fixture(
            name: "IG",
            acceptedPaymentMethods: [AcceptedPaymentMethod(paymentMethodName: "銀行轉帳", fees: [])]
        ),
    ]

    /// 蝦皮使用信用卡的既有訂單，費用依序是包材費、蝦皮的平台手續費與信用卡組合的金流手續費
    private let shopeeOrder = LedgerOrder.fixture(
        orderSource: "蝦皮",
        categories: ["美妝"],
        paymentMethod: "信用卡",
        feeEntries: [
            OrderFeeEntry.fixture(
                name: "包材費",
                calculation: .fixedAmount,
                value: Decimal.literal("30")
            ),
            OrderFeeEntry.fixture(
                name: "平台手續費",
                value: Decimal.literal("0.05"),
                origin: .orderSource
            ),
            OrderFeeEntry.fixture(
                name: "金流手續費",
                value: Decimal.literal("0.02"),
                origin: .paymentMethod
            ),
        ]
    )

    /// IG 不接受信用卡的既有訂單，照存檔內容保留信用卡與信用卡組合的金流手續費
    private let unconfiguredOrder = LedgerOrder.fixture(
        orderSource: "IG",
        categories: ["美妝"],
        paymentMethod: "信用卡",
        feeEntries: [
            OrderFeeEntry.fixture(
                name: "金流手續費",
                value: Decimal.literal("0.02"),
                origin: .paymentMethod
            ),
        ]
    )

    /// 驗證依主檔的無卡旗標判斷付款方式，不在主檔的名稱視為非無卡
    ///
    /// - Parameter testCase: 測試輸入與字面值預期結果
    @Test(arguments: [
        PaymentMethodCardlessCase(paymentMethod: "信用卡", isCardless: false),
        PaymentMethodCardlessCase(paymentMethod: "無卡存款", isCardless: true),
        PaymentMethodCardlessCase(paymentMethod: "未知付款方式", isCardless: false),
    ])
    func selectedPaymentMethodFlags_依付款方式查主檔_回傳無卡旗標(testCase: PaymentMethodCardlessCase) {
        // Given
        var state = OrderEditFeature.State(
            id: UUID(0),
            options: OrderEditOptions(
                paymentMethods: paymentMethodCatalog,
                calendar: TestEnvironment.fixedCalendar()
            ),
            currentDate: TestEnvironment.fixedNow
        )
        state.draft.paymentMethod = testCase.paymentMethod

        // When
        let isActualCardless = state.selectedPaymentMethodFlags.isCardless

        // Then
        #expect(isActualCardless == testCase.isCardless)
    }

    /// 驗證對帳狀態欄位只在付款方式為無卡或銀行匯款時顯示，不在主檔的名稱不顯示
    ///
    /// - Parameter testCase: 測試輸入與字面值預期結果
    @Test(arguments: [
        ReconciliationRowCase(paymentMethod: "信用卡", shouldShowRow: false),
        ReconciliationRowCase(paymentMethod: "無卡存款", shouldShowRow: true),
        ReconciliationRowCase(paymentMethod: "orders.edit.label.bankTransfer", shouldShowRow: true),
        ReconciliationRowCase(paymentMethod: "未知付款方式", shouldShowRow: false),
    ])
    func shouldShowReconciliationStatusRow_依付款方式旗標_無卡或匯款才顯示(testCase: ReconciliationRowCase) {
        // Given
        var state = OrderEditFeature.State(
            id: UUID(0),
            options: OrderEditOptions(
                paymentMethods: paymentMethodCatalog,
                calendar: TestEnvironment.fixedCalendar()
            ),
            currentDate: TestEnvironment.fixedNow
        )
        state.draft.paymentMethod = testCase.paymentMethod

        // When
        let shouldShowActualRow = state.shouldShowReconciliationStatusRow

        // Then
        #expect(shouldShowActualRow == testCase.shouldShowRow)
    }

    /// 驗證依主檔的銀行匯款旗標判斷付款方式，只有銀行匯款方式的旗標為真
    ///
    /// - Parameter testCase: 測試輸入與字面值預期結果
    @Test(arguments: [
        BankTransferCase(paymentMethod: "信用卡", isBankTransfer: false),
        BankTransferCase(paymentMethod: "orders.edit.label.bankTransfer", isBankTransfer: true),
    ])
    func selectedPaymentMethodFlags_依付款方式查主檔_回傳匯款旗標(testCase: BankTransferCase) {
        // Given
        var state = OrderEditFeature.State(
            id: UUID(0),
            options: OrderEditOptions(
                paymentMethods: paymentMethodCatalog,
                calendar: TestEnvironment.fixedCalendar()
            ),
            currentDate: TestEnvironment.fixedNow
        )
        state.draft.paymentMethod = testCase.paymentMethod

        // When
        let isActualBankTransfer = state.selectedPaymentMethodFlags.isBankTransfer

        // Then
        #expect(isActualBankTransfer == testCase.isBankTransfer)
    }

    // spectra-scenario: order-editor-options / No order source, no payment method
    /// 驗證訂單來源空白時付款方式列不能點選，選了訂單來源後才能點選
    ///
    /// - Parameter testCase: 草稿的訂單來源與字面值預期結果
    @Test(arguments: [
        PaymentMethodSelectableCase(orderSource: "", isSelectable: false),
        PaymentMethodSelectableCase(orderSource: "蝦皮", isSelectable: true),
    ])
    func isPaymentMethodSelectable_依訂單來源是否已選_決定能否點選(testCase: PaymentMethodSelectableCase) {
        // Given
        var state = makeState()
        state.draft.orderSource = testCase.orderSource

        // When
        let isActualSelectable = state.isPaymentMethodSelectable

        // Then
        #expect(isActualSelectable == testCase.isSelectable)
    }

    // spectra-scenario: order-editor-options / The picker lists only accepted payment methods
    /// 驗證選了蝦皮後，付款方式選擇器只列蝦皮接受的信用卡與蝦皮錢包，不列主檔裡的銀行轉帳
    @Test
    func paymentMethodOptions_已選蝦皮_只列出蝦皮接受的付款方式() {
        // Given
        var state = makeState()
        state.draft.orderSource = "蝦皮"

        // When
        let names = state.paymentMethodOptions

        // Then
        #expect(Set(names) == ["信用卡", "蝦皮錢包"])
        #expect(!names.contains("銀行轉帳"))
    }

    /// 驗證訂單來源接受的付款方式依名稱自然排序 (A2 排在 A10 前)，不依主檔設定的順序
    @Test
    func paymentMethodOptions_接受清單未排序_依名稱自然排序() {
        // Given
        let unsortedOptions = OrderEditOptions(
            orderSourceInfos: [
                OrderSourceInfo.fixture(
                    name: "蝦皮",
                    acceptedPaymentMethods: [
                        AcceptedPaymentMethod(paymentMethodName: "A10", fees: []),
                        AcceptedPaymentMethod(paymentMethodName: "A2", fees: []),
                    ]
                ),
            ],
            calendar: TestEnvironment.fixedCalendar()
        )
        let state = OrderEditFeature.State(
            original: LedgerOrder.fixture(orderSource: "蝦皮"),
            id: UUID(0),
            options: unsortedOptions,
            currentDate: TestEnvironment.fixedNow
        )

        // When
        let names = state.paymentMethodOptions

        // Then
        #expect(names == ["A2", "A10"])
    }

    /// 驗證尚未選訂單來源，或訂單來源已不在主檔時，付款方式選擇器沒有選項
    ///
    /// - Parameter orderSource: 草稿的訂單來源，空白或不在主檔
    @Test(arguments: ["", "不存在的來源"])
    func paymentMethodOptions_沒有訂單來源或來源不在主檔_沒有選項(orderSource: String) {
        // Given
        var state = makeState()
        state.draft.orderSource = orderSource

        // When
        let names = state.paymentMethodOptions

        // Then
        #expect(names == [])
    }

    /// 驗證尚未開啟選擇器時，點選付款方式按鈕會推入付款方式選擇器，並把 `pickerRoute` 設為 `.paymentMethod`
    @Test
    @MainActor
    func pickers_點選付款方式按鈕時尚未開啟選擇器_推入付款方式選擇器() async {
        // Given
        let initial = OrderEditFeature.State(id: UUID(0), currentDate: TestEnvironment.fixedNow)
        let store = TestStore(initialState: initial) {
            OrderEditFeature()
        }

        // When
        await store.send(.pickers(.view(.paymentMethodPickerTapped))) {
            $0.pickers.pickerRoute = .paymentMethod
        }

        // Then
        #expect(store.state.pickers.pickerRoute == .paymentMethod)
    }

    /// 驗證草稿尚無付款方式時，選取付款方式後草稿的 `paymentMethod` 寫入所選名稱
    @Test
    @MainActor
    func pickers_選取付款方式且草稿尚無付款方式_更新草稿() async {
        // Given
        let initial = OrderEditFeature.State(id: UUID(0), currentDate: TestEnvironment.fixedNow)
        let store = TestStore(initialState: initial) {
            OrderEditFeature()
        }

        // When
        await store.send(.pickers(.view(.paymentMethodSelected("信用卡"))))

        // Then
        await store.receive(\.pickers.delegate.paymentMethodSelected, "信用卡") {
            $0.draft.paymentMethod = "信用卡"
        }
        #expect(store.state.draft.paymentMethod == "信用卡")
    }

    // spectra-scenario: order-fee-items / Selecting the order source and payment method brings in their fees
    /// 驗證新訂單選了蝦皮後，自動帶入的刷卡手續費保留，並接上蝦皮的平台手續費且來源為訂單來源
    @Test
    @MainActor
    func pickers_新訂單選取訂單來源_帶入來源費用並保留自動帶入的費用() async {
        // Given
        let store = TestStore(initialState: makeState()) {
            OrderEditFeature()
        }

        // When
        await store.send(.pickers(.view(.orderSourceSelected("蝦皮"))))

        // Then
        await store.receive(\.pickers.delegate.orderSourceSelected, "蝦皮") {
            $0.draft.orderSource = "蝦皮"
            $0.draft.feeEntries = [
                OrderFeeEntry.fixture(name: "刷卡手續費", value: Decimal.literal("0.015")),
                OrderFeeEntry.fixture(
                    name: "平台手續費",
                    value: Decimal.literal("0.05"),
                    origin: .orderSource
                ),
            ]
        }
    }

    // spectra-scenario: order-fee-items / Selecting the order source and payment method brings in their fees
    /// 驗證已選蝦皮的訂單選了信用卡後，保留原有費用並接上蝦皮信用卡組合的金流手續費
    @Test
    @MainActor
    func pickers_已選訂單來源後選取付款方式_帶入付款方式組合的費用() async {
        // Given
        var initial = makeState()
        initial.draft.orderSource = "蝦皮"
        initial.draft.feeEntries = [
            OrderFeeEntry.fixture(name: "刷卡手續費", value: Decimal.literal("0.015")),
            OrderFeeEntry.fixture(
                name: "平台手續費",
                value: Decimal.literal("0.05"),
                origin: .orderSource
            ),
        ]
        let store = TestStore(initialState: initial) {
            OrderEditFeature()
        }

        // When
        await store.send(.pickers(.view(.paymentMethodSelected("信用卡"))))

        // Then
        await store.receive(\.pickers.delegate.paymentMethodSelected, "信用卡") {
            $0.draft.paymentMethod = "信用卡"
            $0.draft.feeEntries.append(
                OrderFeeEntry.fixture(
                    name: "金流手續費",
                    value: Decimal.literal("0.02"),
                    origin: .paymentMethod
                )
            )
        }
    }

    // spectra-scenario: order-fee-items / A brought-in fee replaces a same-name entry
    /// 驗證訂單已有手動加入的平台手續費 3% 時，選了蝦皮後只剩一筆平台手續費，數值換成蝦皮設定的 5% 且來源改為訂單來源
    @Test
    @MainActor
    func pickers_選取訂單來源且已有同名費用_以來源設定取代() async {
        // Given
        var initial = makeState()
        initial.draft.feeEntries = [
            OrderFeeEntry.fixture(name: "平台手續費", value: Decimal.literal("0.03")),
        ]
        let store = TestStore(initialState: initial) {
            OrderEditFeature()
        }

        // When
        await store.send(.pickers(.view(.orderSourceSelected("蝦皮"))))

        // Then
        await store.receive(\.pickers.delegate.orderSourceSelected, "蝦皮") {
            $0.draft.orderSource = "蝦皮"
            $0.draft.feeEntries = [
                OrderFeeEntry.fixture(
                    name: "平台手續費",
                    value: Decimal.literal("0.05"),
                    origin: .orderSource
                ),
            ]
        }
    }

    // spectra-scenario: order-fee-items / Switching between sources / order source switches
    /// 驗證蝦皮信用卡的訂單換到也接受信用卡的官網時，保留信用卡並把金流手續費換成官網的 2.75%，包材費保留
    @Test
    @MainActor
    func pickers_從蝦皮信用卡換到接受信用卡的官網_保留付款方式並換成官網費用() async {
        // Given
        let store = TestStore(initialState: makeState(original: shopeeOrder)) {
            OrderEditFeature()
        }

        // When
        await store.send(.pickers(.view(.orderSourceSelected("官網"))))

        // Then
        await store.receive(\.pickers.delegate.orderSourceSelected, "官網") {
            $0.draft.orderSource = "官網"
            $0.draft.feeEntries = [
                OrderFeeEntry.fixture(
                    name: "包材費",
                    calculation: .fixedAmount,
                    value: Decimal.literal("30")
                ),
                OrderFeeEntry.fixture(
                    name: "金流手續費",
                    value: Decimal.literal("0.0275"),
                    origin: .paymentMethod
                ),
            ]
        }
        #expect(store.state.draft.paymentMethod == "信用卡")
        #expect(store.state.shouldReselectPaymentMethod == false)
    }

    // spectra-scenario: order-fee-items / Switching between sources / order source switches
    /// 驗證蝦皮信用卡的訂單換到只接受銀行轉帳的 IG 時，付款方式清空並移除金流手續費，包材費保留且要求重新選擇付款方式
    @Test
    @MainActor
    func pickers_從蝦皮信用卡換到不接受信用卡的IG_清空付款方式並移除其費用() async {
        // Given
        let store = TestStore(initialState: makeState(original: shopeeOrder)) {
            OrderEditFeature()
        }

        // When
        await store.send(.pickers(.view(.orderSourceSelected("IG"))))

        // Then
        await store.receive(\.pickers.delegate.orderSourceSelected, "IG") {
            $0.draft.orderSource = "IG"
            $0.draft.paymentMethod = ""
            $0.draft.feeEntries = [
                OrderFeeEntry.fixture(
                    name: "包材費",
                    calculation: .fixedAmount,
                    value: Decimal.literal("30")
                ),
            ]
            $0.shouldReselectPaymentMethod = true
        }
        #expect(store.state.isPaymentMethodSelectable)
    }

    // spectra-scenario: order-editor-options / A payment method cleared by a source change must be chosen again
    /// 驗證換到 IG 清空付款方式後，重新選了銀行轉帳，存檔要求的限制解除，草稿可以存檔
    @Test
    @MainActor
    func pickers_清空付款方式後重選付款方式_解除存檔限制() async {
        // Given
        var initial = makeState(original: shopeeOrder)
        initial.draft.orderSource = "IG"
        initial.draft.paymentMethod = ""
        initial.draft.feeEntries = []
        initial.shouldReselectPaymentMethod = true
        let store = TestStore(initialState: initial) {
            OrderEditFeature()
        }

        // When
        await store.send(.pickers(.view(.paymentMethodSelected("銀行轉帳"))))

        // Then
        await store.receive(\.pickers.delegate.paymentMethodSelected, "銀行轉帳") {
            $0.draft.paymentMethod = "銀行轉帳"
            $0.shouldReselectPaymentMethod = false
        }
        #expect(store.state.canSave)
    }

    // spectra-scenario: order-editor-options / A payment method cleared by a source change must be chosen again
    /// 驗證換到 IG 清空付款方式後尚未重選時按下存檔，不送存檔請求也不關閉表單，狀態維持原樣
    @Test
    @MainActor
    func saveTapped_換來源清空付款方式後尚未重選_保留表單且不送存檔請求() async {
        // Given
        var initial = makeState(original: shopeeOrder)
        initial.draft.orderSource = "IG"
        initial.draft.paymentMethod = ""
        initial.draft.feeEntries = []
        initial.shouldReselectPaymentMethod = true
        let dismissCount = LockIsolated(0)
        let store = TestStore(initialState: initial) {
            OrderEditFeature()
        } withDependencies: {
            $0.dismiss = DismissEffect {
                dismissCount.withValue {
                    $0 += 1
                }
            }
        }

        // When
        await store.send(.view(.saveTapped))

        // Then
        await store.finish()
        #expect(store.state == initial)
        #expect(store.state.hasRequiredFields)
        #expect(store.state.canSave == false)
        #expect(dismissCount.value == 0)
    }

    // spectra-scenario: order-editor-options / A payment method cleared by a source change must be chosen again
    /// 驗證換到 IG 並重新選了銀行轉帳後按下存檔，送出存檔請求並關閉表單，草稿帶著 IG 與銀行轉帳
    @Test
    @MainActor
    func saveTapped_換來源並重選付款方式後_送出存檔請求並關閉() async {
        // Given
        var initial = makeState(original: shopeeOrder)
        initial.draft.orderSource = "IG"
        initial.draft.paymentMethod = "銀行轉帳"
        initial.draft.feeEntries = []
        let dismissCount = LockIsolated(0)
        let store = TestStore(initialState: initial) {
            OrderEditFeature()
        } withDependencies: {
            $0.dismiss = DismissEffect {
                dismissCount.withValue {
                    $0 += 1
                }
            }
        }

        // When
        await store.send(.view(.saveTapped))

        // Then
        await store.receive(\.delegate.saveRequested)
        await store.finish()
        #expect(store.state.canSave)
        #expect(store.state.draft.orderSource == "IG")
        #expect(store.state.draft.paymentMethod == "銀行轉帳")
        #expect(dismissCount.value == 1)
    }

    // spectra-scenario: order-editor-options / A payment method cleared by a source change must be chosen again
    /// 驗證從未選過付款方式的新訂單選了 IG 後，付款方式維持空白也不要求重選，必填齊全時可以存檔
    @Test
    @MainActor
    func pickers_從未選過付款方式的新訂單選取訂單來源_不要求重選付款方式() async {
        // Given
        var initial = makeState()
        initial.draft.customerName = "林書宇"
        initial.draft.categories = ["美妝"]
        let store = TestStore(initialState: initial) {
            OrderEditFeature()
        }

        // When
        await store.send(.pickers(.view(.orderSourceSelected("IG"))))

        // Then
        await store.receive(\.pickers.delegate.orderSourceSelected, "IG") {
            $0.draft.orderSource = "IG"
        }
        #expect(store.state.shouldReselectPaymentMethod == false)
        #expect(store.state.canSave)
    }

    /// 驗證選到目前已選的訂單來源時，不算變更：付款方式與費用維持原樣，不因組合沒有設定而清空
    @Test
    @MainActor
    func pickers_選取目前已選的訂單來源_草稿與重選要求維持原樣() async {
        // Given
        let initial = makeState(original: unconfiguredOrder)
        let store = TestStore(initialState: initial) {
            OrderEditFeature()
        }

        // When
        await store.send(.pickers(.view(.orderSourceSelected("IG"))))

        // Then
        await store.receive(\.pickers.delegate.orderSourceSelected, "IG")
        #expect(store.state.draft == initial.draft)
        #expect(store.state.shouldReselectPaymentMethod == false)
    }

    /// 驗證選到目前已選的付款方式時，不算變更：付款方式帶入的費用維持原樣，不因組合沒有設定而移除
    @Test
    @MainActor
    func pickers_選取目前已選的付款方式_費用維持原樣() async {
        // Given
        let initial = makeState(original: unconfiguredOrder)
        let store = TestStore(initialState: initial) {
            OrderEditFeature()
        }

        // When
        await store.send(.pickers(.view(.paymentMethodSelected("信用卡"))))

        // Then
        await store.receive(\.pickers.delegate.paymentMethodSelected, "信用卡")
        #expect(store.state.draft == initial.draft)
    }

    // spectra-scenario: order-editor-options / An unconfigured combination on an existing order is shown as stored
    /// 驗證既有訂單的訂單來源 IG 不接受它的付款方式信用卡時，編輯器照存檔內容顯示信用卡與原有費用，沒有變更也可以存檔
    @Test
    func init_既有訂單的組合沒有設定_付款方式與費用照原樣顯示() {
        // Given

        // When
        let state = makeState(original: unconfiguredOrder)

        // Then
        #expect(state.draft.paymentMethod == "信用卡")
        #expect(state.draft.feeEntries == unconfiguredOrder.feeEntries)
        #expect(state.isDirty == false)
        #expect(state.canSave)
    }
}

// MARK: - Nested Types

extension OrderEditFeaturePaymentMethodTests {

    /// 付款方式的銀行匯款旗標案例
    struct BankTransferCase: Sendable {

        /// 要查詢的付款方式名稱
        let paymentMethod: String

        /// 預期是否為銀行匯款
        let isBankTransfer: Bool
    }

    /// 付款方式的對帳狀態欄位顯示案例
    struct ReconciliationRowCase: Sendable {

        /// 要查詢的付款方式名稱
        let paymentMethod: String

        /// 預期是否顯示對帳狀態欄位
        let shouldShowRow: Bool
    }

    /// 付款方式的無卡旗標案例
    struct PaymentMethodCardlessCase: Sendable {

        /// 要查詢的付款方式名稱
        let paymentMethod: String

        /// 預期是否為無卡付款方式
        let isCardless: Bool
    }

    /// 付款方式列能否點選的案例
    struct PaymentMethodSelectableCase: Sendable {

        /// 草稿的訂單來源
        let orderSource: String

        /// 預期付款方式列是否可以點選
        let isSelectable: Bool
    }
}

// MARK: - Private Method

private extension OrderEditFeaturePaymentMethodTests {

    /// 三種來源、三種付款方式與費用項目組成的表單選項
    var options: OrderEditOptions {
        OrderEditOptions(
            orderSources: ["IG", "官網", "蝦皮"],
            paymentMethods: [
                PaymentMethodInfo(name: "信用卡", flags: .none),
                PaymentMethodInfo(name: "蝦皮錢包", flags: .none),
                PaymentMethodInfo(name: "銀行轉帳", flags: .none),
            ],
            feeItems: feeItems,
            orderSourceInfos: orderSourceInfos,
            calendar: TestEnvironment.fixedCalendar()
        )
    }

    /// 以主檔選項建立表單狀態
    ///
    /// - Parameter original: 要編輯的訂單；`nil` 表示新訂單
    /// - Returns: 識別碼固定為 `UUID(0)`、目前日期固定為 `TestEnvironment.fixedNow` 的表單狀態
    func makeState(original: LedgerOrder? = nil) -> OrderEditFeature.State {
        OrderEditFeature.State(
            original: original,
            id: UUID(0),
            options: options,
            currentDate: TestEnvironment.fixedNow
        )
    }
}
