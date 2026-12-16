//
//  OrdersFeatureOptionWritesTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/10/9.
//

import ComposableArchitecture
import Foundation
import Testing

@testable import BuyLedger

/// `OrdersFeature` 的單元測試，以 `TestStore` 逐步驗證主檔選項的新增請求、寫入結果、來源表單改用主檔目錄與新編輯器讀到的目錄
@MainActor
@Suite(.dependencies(TestEnvironment.fixDateEnvironment))
struct OrdersFeatureOptionWritesTests {

    /// 驗證編輯表單的選擇器按下新增類別時，名稱去除頭尾空白後，連同來源表單識別值交給根功能，主檔與草稿都不變
    @Test
    func presentation_新增類別_轉送來源表單的新增請求() async {
        // Given
        let initial = OrdersFeatureTestSupport.makeOptionState()
        let store = TestStore(initialState: initial) {
            OrdersFeature()
        }
        let request = LookupAdditionRequest(
            id: UUID(0),
            kind: .category,
            name: "香氛",
            flags: .none
        )

        // When
        await store.send(
            .presentation(
                .destination(.presented(.edit(.pickers(.view(.addCategoryTapped(" 香氛 "))))))
            )
        )

        // Then
        await store.receive(
            \.presentation.destination.presented.edit.pickers.delegate,
            .addOptionRequested(kind: .category, name: "香氛", flags: .none)
        )
        await store.receive(
            \.presentation.destination.presented.edit.delegate,
            .addOptionRequested(kind: .category, name: "香氛", flags: .none)
        )
        await store.receive(\.presentation.delegate, .optionAddRequested(request))
        await store.receive(\.delegate, .optionAddRequested(request))
        #expect(store.state.lookupCatalog.categories == ["美妝"])
        #expect(store.state.presentation.destination?.edit?.draft.categories == ["美妝"])
        await store.finish()
    }

    /// 驗證根功能回報類別新增成功時，來源表單的選項加入新類別並設為草稿的選取，共享主檔清單不在此更新
    @Test
    func rootRequest_新增類別寫入成功_加入清單並選取() async {
        // Given
        let initial = OrdersFeatureTestSupport.makeOptionState()
        let store = TestStore(initialState: initial) {
            OrdersFeature()
        }
        let request = LookupAdditionRequest(
            id: UUID(0),
            kind: .category,
            name: "香氛",
            flags: .none
        )

        // When
        await store.send(.rootRequest(.optionAdditionCompleted(request, isStored: true))) {
            $0.presentation.destination?.modify(\.edit) {
                $0.pickers.options.categories = ["美妝", "香氛"]
                $0.draft.categories = ["香氛"]
            }
        }

        // Then
        #expect(store.state.presentation.destination?.edit?.draft.categories == ["香氛"])
        #expect(store.state.lookupCatalog.categories == ["美妝"])
        await store.finish()
    }

    /// 驗證來源表單已關閉、同一筆訂單重開為表單 B 後，表單 A 的新增結果晚到時，表單 B 的識別值與內容都不變，主檔清單也維持原樣
    @Test
    func rootRequest_來源表單已關閉且重開_不改新表單() async {
        // Given
        let original = LedgerOrder.fixture(id: "O1", categories: ["美妝"])
        let formB = OrderEditFeature.State(
            original: original,
            id: UUID(1),
            options: OrderEditOptions(
                categories: ["美妝"],
                calendar: TestEnvironment.fixedCalendar()
            ),
            currentDate: TestEnvironment.fixedNow
        )
        var initial = OrdersFeatureTestSupport.makeOptionState()
        initial.$orders.withLock {
            $0 = [original]
        }
        initial.$lookupCatalog = SharedReader(value: LookupCatalog(categories: ["美妝", "香氛"]))
        initial.list.$lookupCatalog = initial.$lookupCatalog
        initial.presentation.destination = .edit(formB)
        let store = TestStore(initialState: initial) {
            OrdersFeature()
        }
        let request = LookupAdditionRequest(
            id: UUID(0),
            kind: .category,
            name: "香氛",
            flags: .none
        )

        // When
        await store.send(.rootRequest(.optionAdditionCompleted(request, isStored: true)))

        // Then
        #expect(store.state.presentation.destination?.edit?.id == UUID(1))
        #expect(store.state.presentation.destination?.edit == formB)
        #expect(store.state.lookupCatalog.categories == ["美妝", "香氛"])
        await store.finish()
    }

    /// 驗證根功能回報無卡付款方式新增成功時，表單的付款方式選項加入該項並選為草稿付款方式，`selectedPaymentMethodFlags` 的無卡旗標為 `true`
    @Test
    func rootRequest_新增無卡付款方式成功_表單選項與選取保留旗標() async {
        // Given
        let flags = PaymentMethodFlags(
            isCardless: true,
            isBankTransfer: false,
            isCashOnDelivery: false
        )
        let info = PaymentMethodInfo(
            name: "街口支付",
            isCardless: true,
            isBankTransfer: false,
            isCashOnDelivery: false
        )
        let initial = OrdersFeatureTestSupport.makeOptionState()
        initial.$lookupCatalog = SharedReader(
            value: LookupCatalog(categories: ["美妝"], paymentMethods: [info])
        )
        initial.list.$lookupCatalog = initial.$lookupCatalog
        let store = TestStore(initialState: initial) {
            OrdersFeature()
        }
        let request = LookupAdditionRequest(
            id: UUID(0),
            kind: .paymentMethod,
            name: "街口支付",
            flags: flags
        )

        // When
        await store.send(.rootRequest(.optionAdditionCompleted(request, isStored: true))) {
            $0.presentation.destination?.modify(\.edit) {
                $0.pickers.options.paymentMethods = [info]
                $0.draft.paymentMethod = "街口支付"
            }
        }

        // Then
        #expect(store.state.lookupCatalog.paymentMethods == [info])
        #expect(
            store.state.presentation.destination?.edit?.pickers.options.paymentMethods == [info]
        )
        #expect(
            store.state.presentation.destination?.edit?.selectedPaymentMethodFlags.isCardless
                == true
        )
        await store.finish()
    }

    // spectra-scenario: order-editor-options / A payment method added from the picker is accepted by the current source
    /// 驗證新增的付款方式名稱已在主檔且旗標與表單送出的不同時，來源表單選取該付款方式，表單選項與選取的旗標都維持主檔的旗標，不被表單送出的旗標覆蓋
    @Test
    func rootRequest_新增已存在的付款方式且旗標不同_表單選項與選取維持主檔旗標() async {
        // Given
        let catalogInfo = PaymentMethodInfo(name: "信用卡", flags: .none)
        let shopee = OrderSourceInfo.fixture(
            name: "蝦皮",
            acceptedPaymentMethods: [AcceptedPaymentMethod(paymentMethodName: "信用卡", fees: [])]
        )
        let edit = OrderEditFeature.State(
            original: LedgerOrder.fixture(
                orderSource: "蝦皮",
                categories: ["美妝"],
                paymentMethod: "",
                feeEntries: []
            ),
            id: UUID(0),
            options: OrderEditOptions(
                orderSources: ["蝦皮"],
                categories: ["美妝"],
                calendar: TestEnvironment.fixedCalendar()
            ),
            currentDate: TestEnvironment.fixedNow
        )
        let catalog = LookupCatalog(
            orderSourceInfos: [shopee],
            categories: ["美妝"],
            paymentMethods: [catalogInfo]
        )
        let store = TestStore(initialState: makeState(catalog: catalog, edit: edit)) {
            OrdersFeature()
        }
        let request = LookupAdditionRequest(
            id: UUID(0),
            kind: .paymentMethod,
            name: "信用卡",
            flags: PaymentMethodFlags(
                isCardless: true,
                isBankTransfer: false,
                isCashOnDelivery: false
            ),
            orderSourceName: "蝦皮"
        )

        // When
        await store.send(.rootRequest(.optionAdditionCompleted(request, isStored: true))) {
            $0.presentation.destination?.modify(\.edit) {
                $0.pickers.options.paymentMethods = [catalogInfo]
                $0.pickers.options.orderSourceInfos = [shopee]
                $0.draft.paymentMethod = "信用卡"
            }
        }

        // Then
        #expect(
            store.state.presentation.destination?.edit?.selectedPaymentMethodFlags.isCardless
                == false
        )
        await store.finish()
    }

    // spectra-scenario: order-fee-items / Switching between sources
    /// 驗證新增訂單來源 Instagram 後，來源表單改選它，原付款方式不被新來源接受而清空，付款方式帶入的費用移除、其他費用保留
    @Test
    func rootRequest_新增訂單來源成功_付款方式依規則清空並移除付款方式的費用() async {
        // Given
        let shopee = OrderSourceInfo.fixture(
            name: "Shopee",
            acceptedPaymentMethods: [AcceptedPaymentMethod(paymentMethodName: "信用卡", fees: [])]
        )
        let instagram = OrderSourceInfo.fixture(name: "Instagram")
        let edit = OrderEditFeature.State(
            original: LedgerOrder.fixture(
                orderSource: "Shopee",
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
            ),
            id: UUID(0),
            options: OrderEditOptions(
                orderSources: ["Shopee"],
                categories: ["美妝"],
                paymentMethods: [PaymentMethodInfo(name: "信用卡", flags: .none)],
                orderSourceInfos: [shopee],
                calendar: TestEnvironment.fixedCalendar()
            ),
            currentDate: TestEnvironment.fixedNow
        )
        let catalog = LookupCatalog(
            orderSourceInfos: [instagram, shopee],
            categories: ["美妝"],
            paymentMethods: [PaymentMethodInfo(name: "信用卡", flags: .none)]
        )
        let store = TestStore(initialState: makeState(catalog: catalog, edit: edit)) {
            OrdersFeature()
        }
        let request = LookupAdditionRequest(
            id: UUID(0),
            kind: .orderSource,
            name: "Instagram",
            flags: .none
        )

        // When
        await store.send(.rootRequest(.optionAdditionCompleted(request, isStored: true))) {
            $0.presentation.destination?.modify(\.edit) {
                $0.pickers.options.orderSources = ["Instagram", "Shopee"]
                $0.pickers.options.orderSourceInfos = [instagram, shopee]
                $0.draft.orderSource = "Instagram"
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
        }

        // Then
        #expect(store.state.presentation.destination?.edit?.canSave == false)
        await store.finish()
    }

    // spectra-scenario: order-editor-options / A payment method added from the picker is accepted by the current source
    /// 驗證新增付款方式 LinePay 後，來源表單選取它，費用換成 LinePay 組合的設定，費用項目與訂單來源設定改用主檔目錄
    @Test
    func rootRequest_新增付款方式成功_費用換成新組合的設定() async {
        // Given
        let visa = PaymentMethodInfo(name: "Visa", flags: .none)
        let linePay = PaymentMethodInfo(name: "LinePay", flags: .none)
        let gatewayFeeItem = FeeItemInfo.fixture(name: "金流手續費")
        let shopee = OrderSourceInfo.fixture(
            name: "Shopee",
            acceptedPaymentMethods: [
                AcceptedPaymentMethod(
                    paymentMethodName: "Visa",
                    fees: [FeeItemValue(feeItemName: "金流手續費", value: Decimal.literal("0.02"))]
                ),
                AcceptedPaymentMethod(
                    paymentMethodName: "LinePay",
                    fees: [FeeItemValue(feeItemName: "金流手續費", value: Decimal.literal("0.03"))]
                ),
            ]
        )
        let edit = OrderEditFeature.State(
            original: LedgerOrder.fixture(
                orderSource: "Shopee",
                categories: ["美妝"],
                paymentMethod: "Visa",
                feeEntries: [
                    OrderFeeEntry.fixture(
                        name: "包材費",
                        calculation: .fixedAmount,
                        value: Decimal.literal("30")
                    ),
                    OrderFeeEntry.fixture(
                        name: "金流手續費",
                        value: Decimal.literal("0.02"),
                        origin: .paymentMethod
                    ),
                ]
            ),
            id: UUID(0),
            options: OrderEditOptions(
                orderSources: ["Shopee"],
                categories: ["美妝"],
                paymentMethods: [visa],
                calendar: TestEnvironment.fixedCalendar()
            ),
            currentDate: TestEnvironment.fixedNow
        )
        let catalog = LookupCatalog(
            orderSourceInfos: [shopee],
            categories: ["美妝"],
            paymentMethods: [visa, linePay],
            feeItems: [gatewayFeeItem]
        )
        let store = TestStore(initialState: makeState(catalog: catalog, edit: edit)) {
            OrdersFeature()
        }
        let request = LookupAdditionRequest(
            id: UUID(0),
            kind: .paymentMethod,
            name: "LinePay",
            flags: .none,
            orderSourceName: "Shopee"
        )

        // When
        await store.send(.rootRequest(.optionAdditionCompleted(request, isStored: true))) {
            $0.presentation.destination?.modify(\.edit) {
                $0.pickers.options.paymentMethods = [linePay, visa]
                $0.pickers.options.orderSourceInfos = [shopee]
                $0.pickers.options.feeItems = [gatewayFeeItem]
                $0.draft.paymentMethod = "LinePay"
                $0.draft.feeEntries = [
                    OrderFeeEntry.fixture(
                        name: "包材費",
                        calculation: .fixedAmount,
                        value: Decimal.literal("30")
                    ),
                    OrderFeeEntry.fixture(
                        name: "金流手續費",
                        value: Decimal.literal("0.03"),
                        origin: .paymentMethod
                    ),
                ]
            }
        }

        // Then
        #expect(store.state.presentation.destination?.edit?.canSave == true)
        await store.finish()
    }

    // spectra-scenario: order-editor-options / A payment method cleared by a source change must be chosen again
    /// 驗證送出新增付款方式後、完成前訂單來源改成不接受原付款方式的 Instagram 時，完成後選項換成新主檔，但不選取新付款方式，付款方式維持空白、仍要求重選而不能存檔
    @Test
    func rootRequest_新增付款方式完成前已改訂單來源_不選取付款方式且仍要求重選() async {
        // Given
        let visa = PaymentMethodInfo(name: "Visa", flags: .none)
        let atm = PaymentMethodInfo(name: "ATM", flags: .none)
        let linePay = PaymentMethodInfo(name: "LinePay", flags: .none)
        let shopee = OrderSourceInfo.fixture(
            name: "Shopee",
            acceptedPaymentMethods: [AcceptedPaymentMethod(paymentMethodName: "Visa", fees: [])]
        )
        let shopeeWithLinePay = OrderSourceInfo.fixture(
            name: "Shopee",
            acceptedPaymentMethods: [
                AcceptedPaymentMethod(paymentMethodName: "Visa", fees: []),
                AcceptedPaymentMethod(paymentMethodName: "LinePay", fees: []),
            ]
        )
        let instagram = OrderSourceInfo.fixture(
            name: "Instagram",
            acceptedPaymentMethods: [AcceptedPaymentMethod(paymentMethodName: "ATM", fees: [])]
        )
        var edit = OrderEditFeature.State(
            original: LedgerOrder.fixture(
                orderSource: "Shopee",
                categories: ["美妝"],
                paymentMethod: "Visa",
                feeEntries: []
            ),
            id: UUID(0),
            options: OrderEditOptions(
                orderSources: ["Instagram", "Shopee"],
                categories: ["美妝"],
                paymentMethods: [atm, visa],
                orderSourceInfos: [instagram, shopee],
                calendar: TestEnvironment.fixedCalendar()
            ),
            currentDate: TestEnvironment.fixedNow
        )
        // 送出新增後使用者改選 Instagram，Instagram 不接受 Visa，付款方式被清空並要求重選
        edit.draft.orderSource = "Instagram"
        edit.draft.paymentMethod = ""
        edit.shouldReselectPaymentMethod = true
        let catalog = LookupCatalog(
            orderSourceInfos: [instagram, shopeeWithLinePay],
            categories: ["美妝"],
            paymentMethods: [atm, linePay, visa]
        )
        let store = TestStore(initialState: makeState(catalog: catalog, edit: edit)) {
            OrdersFeature()
        }
        let request = LookupAdditionRequest(
            id: UUID(0),
            kind: .paymentMethod,
            name: "LinePay",
            flags: .none,
            orderSourceName: "Shopee"
        )

        // When
        await store.send(.rootRequest(.optionAdditionCompleted(request, isStored: true))) {
            $0.presentation.destination?.modify(\.edit) {
                $0.pickers.options.paymentMethods = [atm, linePay, visa]
                $0.pickers.options.orderSourceInfos = [instagram, shopeeWithLinePay]
            }
        }

        // Then
        #expect(store.state.presentation.destination?.edit?.draft.paymentMethod == "")
        #expect(store.state.presentation.destination?.edit?.shouldReselectPaymentMethod == true)
        #expect(store.state.presentation.destination?.edit?.hasRequiredFields == true)
        #expect(store.state.presentation.destination?.edit?.canSave == false)
        await store.finish()
    }

    // spectra-scenario: order-editor-options / The picker lists only accepted payment methods
    /// 驗證容器建立後主檔刪除蝦皮接受的信用卡，不重新啟動 App，重新開啟的訂單編輯器取得的訂單來源設定已不含信用卡
    ///
    /// - Throws: 容器沒有開啟新訂單的編輯器時丟出
    @Test
    func presentNewOrder_主檔刪除接受的付款方式後_新編輯器的選項不再含該付款方式() async throws {
        try await LookupCatalog.withIsolatedStorage {
            // Given
            let shopeeAfterDeletion = OrderSourceInfo.fixture(
                name: "蝦皮",
                acceptedPaymentMethods: [
                    AcceptedPaymentMethod(paymentMethodName: "蝦皮錢包", fees: []),
                ]
            )
            @Shared(.lookupCatalog) var sharedCatalog: LookupCatalog
            var state = OrdersFeature.State()
            $sharedCatalog.withLock {
                $0.orderSourceInfos = [shopeeAfterDeletion]
            }

            // When
            state.presentNewOrder(
                id: UUID(0),
                now: TestEnvironment.fixedNow,
                calendar: TestEnvironment.fixedCalendar()
            )

            // Then
            let edit = try #require(state.presentation.destination?.edit)
            #expect(edit.pickers.options.orderSourceInfos == [shopeeAfterDeletion])
        }
    }

    /// 驗證編輯表單送出的新增選項請求保留識別值、種類、名稱與旗標
    @Test
    func presentation_新增主檔選項_轉送來源表單與旗標且不開啟詳情() async {
        // Given
        var state = OrdersFeatureTestSupport.makeOptionState()
        state.presentation.destination = .edit(
            OrderEditFeature.State(id: UUID(5), currentDate: TestEnvironment.fixedNow)
        )
        let flags = PaymentMethodFlags(
            isCardless: true,
            isBankTransfer: false,
            isCashOnDelivery: false
        )
        let request = LookupAdditionRequest(
            id: UUID(5),
            kind: .category,
            name: "新類別",
            flags: flags
        )
        let store = TestStore(initialState: state) {
            OrdersFeature()
        }

        // When
        await store.send(
            .presentation(
                .destination(
                    .presented(
                        .edit(
                            .delegate(
                                .addOptionRequested(kind: .category, name: "新類別", flags: flags)
                            )
                        )
                    )
                )
            )
        )

        // Then
        await store.receive(\.presentation.delegate, .optionAddRequested(request))
        await store.receive(\.delegate, .optionAddRequested(request))
        #expect(store.state.detail.path.isEmpty)
        await store.finish()
    }

    /// 驗證表單送出的選項名稱含頭尾空白時，交給根功能前會先去除空白
    @Test
    func presentation_新增主檔選項名稱含空白_轉送去除空白的請求() async {
        // Given
        var state = OrdersFeatureTestSupport.makeOptionState()
        state.presentation.destination = .edit(
            OrderEditFeature.State(id: UUID(5), currentDate: TestEnvironment.fixedNow)
        )
        let request = LookupAdditionRequest(
            id: UUID(5),
            kind: .category,
            name: "新類別",
            flags: .none
        )
        let store = TestStore(initialState: state) {
            OrdersFeature()
        }

        // When
        await store.send(
            .presentation(
                .destination(
                    .presented(
                        .edit(
                            .delegate(
                                .addOptionRequested(kind: .category, name: " 新類別 ", flags: .none)
                            )
                        )
                    )
                )
            )
        )

        // Then
        await store.receive(\.presentation.delegate, .optionAddRequested(request))
        await store.receive(\.delegate, .optionAddRequested(request))
        #expect(store.state.detail.path.isEmpty)
        await store.finish()
    }
}

// MARK: - Private Method

private extension OrdersFeatureOptionWritesTests {

    /// 以指定的主檔目錄與開著的編輯表單建立訂單分頁狀態
    ///
    /// - Parameters:
    ///   - catalog: 容器讀到的主檔目錄
    ///   - edit: 開著的編輯表單
    /// - Returns: 可直接作為 `TestStore` 初始狀態的訂單分頁狀態
    func makeState(catalog: LookupCatalog, edit: OrderEditFeature.State) -> OrdersFeature.State {
        var state = OrdersFeatureTestSupport.makeOptionState()
        state.$lookupCatalog = SharedReader(value: catalog)
        state.list.$lookupCatalog = state.$lookupCatalog
        state.presentation.destination = .edit(edit)
        return state
    }
}
