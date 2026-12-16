//
//  OrderEditOptionsTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/10/7.
//

import ComposableArchitecture
import Foundation
import Testing

@testable import BuyLedger

/// `OrderEditFeature` 與 `OrderEditOptions` 的單元測試，涵蓋初始化整理選項、畫面載入，以及新增選項後的名稱清單、付款方式選取與費用帶入
struct OrderEditOptionsTests {

    // MARK: - Properties

    /// 蝦皮使用信用卡的既有訂單，費用是包材費與信用卡組合的金流手續費
    private let shopeeOrder = LedgerOrder.fixture(
        orderSource: "蝦皮",
        paymentMethod: "信用卡",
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
    )

    // spectra-scenario: order-editor-options / Showing the editor reads no option data from storage
    /// 驗證新訂單表單出現時只設定初始焦點，照片維持已載入，且不呼叫任何服務
    @Test(.dependencies(TestEnvironment.fixDateEnvironment))
    @MainActor
    func task_新訂單且所有服務維持未實作_只設定初始焦點() async {
        // Given
        var initial = OrderEditFeature.State(
            original: nil,
            id: UUID(0),
            options: OrderEditOptions(calendar: TestEnvironment.fixedCalendar()),
            currentDate: TestEnvironment.fixedNow
        )
        initial.photos.photoLoadPhase = .loaded
        let store = TestStore(initialState: initial) {
            OrderEditFeature()
        }

        // When
        await store.send(.view(.task)) {
            $0.focusedField = .customerName
            $0.hasAppliedInitialFocus = true
        }

        // Then
        await store.finish()
        #expect(store.state.photos.photoLoadPhase == .loaded)
    }

    // spectra-scenario: order-editor-options / Showing the editor reads no option data from storage
    /// 驗證照片已載入的既有訂單表單出現時，不呼叫任何服務，也不設定焦點
    @Test(.dependencies(TestEnvironment.fixDateEnvironment))
    @MainActor
    func task_照片已載入的既有訂單且所有服務維持未實作_不讀取任何資料() async {
        // Given
        var initial = OrderEditFeature.State(
            original: LedgerOrder.fixture(),
            id: UUID(0),
            options: OrderEditOptions(calendar: TestEnvironment.fixedCalendar()),
            currentDate: TestEnvironment.fixedNow
        )
        initial.photos.photoLoadPhase = .loaded
        let store = TestStore(initialState: initial) {
            OrderEditFeature()
        }

        // When
        await store.send(.view(.task))

        // Then
        await store.finish()
        #expect(store.state.focusedField == nil)
    }

    /// 驗證選項去重，將草稿已有但選項缺少的值去除前後空白後補入清單，同名付款方式旗標以最後一筆主檔為準，且初始化不算修改
    @Test
    func init_選項重複且缺少草稿值_整理清單並保留付款旗標() {
        // Given
        let cardless = PaymentMethodInfo(
            name: "A",
            isCardless: true,
            isBankTransfer: false,
            isCashOnDelivery: false
        )
        let ordinary = PaymentMethodInfo(
            name: "A",
            isCardless: false,
            isBankTransfer: false,
            isCashOnDelivery: false
        )
        let original = LedgerOrder.fixture(
            currency: .krw,
            orderSource: " B ",
            categories: [" B ", " "],
            paymentMethod: " B ",
            reconciliationStatus: " B ",
            campaignNames: [" B ", " "]
        )
        let options = OrderEditOptions(
            orderSources: ["A", "A"],
            categories: ["A", "A"],
            paymentMethods: [ordinary, cardless],
            reconciliationStatuses: ["A", "A"],
            campaigns: ["A", "A"],
            currencyCodes: [.jpy, .jpy],
            calendar: TestEnvironment.fixedCalendar()
        )

        // When
        let state = OrderEditFeature.State(
            original: original,
            id: UUID(0),
            options: options,
            currentDate: TestEnvironment.fixedNow
        )

        // Then
        #expect(state.pickers.options.orderSources == ["A", "B"])
        #expect(state.pickers.options.categories == ["A", "B"])
        #expect(state.pickers.options.reconciliationStatuses == ["A", "B"])
        #expect(state.pickers.options.campaigns == ["A", "B"])
        #expect(state.pickers.options.currencyCodes == [.jpy, .krw])
        #expect(
            state.pickers.options.paymentMethods == [
                cardless,
                PaymentMethodInfo(
                    name: "B",
                    isCardless: false,
                    isBankTransfer: false,
                    isCashOnDelivery: false
                ),
            ]
        )
        #expect(state.isDirty == false)
    }

    /// 驗證表單建立時整理選項後，費用項目與訂單來源設定原樣保留，不因重建選項清單而被丟掉
    @Test
    func init_選項帶入費用項目與訂單來源設定_整理後原樣保留() {
        // Given
        let feeItems = [
            FeeItemInfo.fixture(name: "刷卡手續費"),
            FeeItemInfo.fixture(name: "包材費", calculation: .fixedAmount, defaultValue: 30),
        ]
        let orderSourceInfos = [
            OrderSourceInfo.fixture(
                name: "蝦皮",
                fees: [FeeItemValue(feeItemName: "平台手續費", value: Decimal.literal("0.05"))]
            ),
        ]
        let options = OrderEditOptions(
            orderSources: ["蝦皮"],
            feeItems: feeItems,
            orderSourceInfos: orderSourceInfos,
            calendar: TestEnvironment.fixedCalendar()
        )

        // When
        let state = OrderEditFeature.State(
            id: UUID(0),
            options: options,
            currentDate: TestEnvironment.fixedNow
        )

        // Then
        #expect(state.pickers.options.feeItems == feeItems)
        #expect(state.pickers.options.orderSourceInfos == orderSourceInfos)
    }

    /// 驗證草稿的付款方式去除空白後與主檔同名時，無卡、匯款與貨到付款的旗標沿用主檔
    @Test
    func init_草稿付款方式存在主檔_保留主檔旗標() {
        // Given
        let method = PaymentMethodInfo(
            name: "A",
            isCardless: true,
            isBankTransfer: true,
            isCashOnDelivery: true
        )
        let options = OrderEditOptions(
            paymentMethods: [method],
            calendar: TestEnvironment.fixedCalendar()
        )

        // When
        let state = OrderEditFeature.State(
            original: LedgerOrder.fixture(paymentMethod: " A "),
            id: UUID(0),
            options: options,
            currentDate: TestEnvironment.fixedNow
        )

        // Then
        #expect(state.pickers.options.paymentMethods == [method])
        #expect(state.selectedPaymentMethodFlags.isCardless)
        #expect(state.selectedPaymentMethodFlags.isBankTransfer)
        #expect(state.selectedPaymentMethodFlags.isCashOnDelivery)
    }

    /// 驗證新增訂單來源、商品類別或對帳狀態時，名稱依自然排序插入 (如 A2 排在 A10 前)，重複名稱不改動清單，其餘選項與行事曆不變
    ///
    /// - Parameter testCase: 測試輸入與字面值預期結果
    @Test(arguments: [
        NameAdditionCase(kind: .orderSource, name: "A2", expectedNames: ["A2", "A10", "A20"]),
        NameAdditionCase(kind: .category, name: "A2", expectedNames: ["A2", "A10", "A20"]),
        NameAdditionCase(
            kind: .reconciliationStatus,
            name: "A2",
            expectedNames: ["A2", "A10", "A20"]
        ),
        NameAdditionCase(kind: .orderSource, name: "A10", expectedNames: ["A10", "A20"]),
        NameAdditionCase(kind: .category, name: "A10", expectedNames: ["A10", "A20"]),
        NameAdditionCase(kind: .reconciliationStatus, name: "A10", expectedNames: ["A10", "A20"]),
    ])
    func applyAddition_新增或重複名稱_自然排序去重並保留其他欄位(testCase: NameAdditionCase) {
        // Given
        let original = OrderEditOptions(
            orderSources: ["A10", "A20"],
            categories: ["A10", "A20"],
            paymentMethods: [PaymentMethodInfo(name: "現金", flags: .none)],
            reconciliationStatuses: ["A10", "A20"],
            campaigns: ["May-JP"],
            currencyCodes: [.twd],
            calendar: TestEnvironment.fixedCalendar()
        )
        var options = original
        let request = LookupAdditionRequest(
            id: UUID(0),
            kind: testCase.kind.lookupKind,
            name: testCase.name,
            flags: .none
        )
        var expected = original
        switch testCase.kind {
        case .orderSource:
            expected.orderSources = testCase.expectedNames

        case .category:
            expected.categories = testCase.expectedNames

        case .reconciliationStatus:
            expected.reconciliationStatuses = testCase.expectedNames
        }

        // When
        options.applyAddition(request)

        // Then
        #expect(options == expected)
    }

    /// 驗證新增付款方式時，`applyAddition` 不動付款方式清單與其他選項，旗標與接受清單由主檔目錄整份替換
    @Test
    func applyAddition_新增付款方式_選項維持不變() {
        // Given
        let original = OrderEditOptions(
            orderSources: ["LINE"],
            categories: ["美妝"],
            paymentMethods: [PaymentMethodInfo(name: "A10", flags: .none)],
            reconciliationStatuses: ["待對帳"],
            campaigns: ["May-JP"],
            currencyCodes: [.jpy],
            calendar: TestEnvironment.fixedCalendar()
        )
        var options = original
        let request = LookupAdditionRequest(
            id: UUID(0),
            kind: .paymentMethod,
            name: "A10",
            flags: PaymentMethodFlags(
                isCardless: true,
                isBankTransfer: false,
                isCashOnDelivery: true
            )
        )

        // When
        options.applyAddition(request)

        // Then
        #expect(options == original)
    }

    // spectra-scenario: order-editor-options / A payment method added from the picker is accepted by the current source
    /// 驗證新增的付款方式名稱已在主檔且旗標與表單送出的不同時，表單選項與選取的旗標都維持主檔的旗標
    @Test
    func applyAddedOption_新增已存在的付款方式且旗標不同_選項與選取維持主檔旗標() {
        // Given
        let catalogInfo = PaymentMethodInfo(name: "信用卡", flags: .none)
        let catalog = LookupCatalog(
            orderSourceInfos: [
                OrderSourceInfo.fixture(
                    name: "蝦皮",
                    acceptedPaymentMethods: [
                        AcceptedPaymentMethod(paymentMethodName: "信用卡", fees: []),
                    ]
                ),
            ],
            paymentMethods: [catalogInfo]
        )
        var state = OrderEditFeature.State(
            original: LedgerOrder.fixture(orderSource: "蝦皮", paymentMethod: ""),
            id: UUID(0),
            options: OrderEditOptions(
                paymentMethods: [catalogInfo],
                calendar: TestEnvironment.fixedCalendar()
            ),
            currentDate: TestEnvironment.fixedNow
        )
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
        state.applyAddedOption(request, catalog: catalog)

        // Then
        #expect(state.pickers.options.paymentMethods == [catalogInfo])
        #expect(state.draft.paymentMethod == "信用卡")
        #expect(state.selectedPaymentMethodFlags.isCardless == false)
    }

    // spectra-scenario: order-editor-options / A payment method added from the picker is accepted by the current source
    /// 驗證新增付款方式後，費用換成新組合的設定，費用項目與訂單來源設定取自寫入後的主檔目錄，不是表單開啟時的舊選項
    @Test
    func applyAddedOption_新增付款方式_費用換成新組合的設定() {
        // Given
        let catalog = LookupCatalog(
            orderSourceInfos: [
                OrderSourceInfo.fixture(
                    name: "蝦皮",
                    acceptedPaymentMethods: [
                        AcceptedPaymentMethod(paymentMethodName: "信用卡", fees: []),
                        AcceptedPaymentMethod(
                            paymentMethodName: "街口支付",
                            fees: [
                                FeeItemValue(feeItemName: "金流手續費", value: Decimal.literal("0.03")),
                            ]
                        ),
                    ]
                ),
            ],
            paymentMethods: [
                PaymentMethodInfo(name: "信用卡", flags: .none),
                PaymentMethodInfo(name: "街口支付", flags: .none),
            ],
            feeItems: [FeeItemInfo.fixture(name: "金流手續費")]
        )
        var state = OrderEditFeature.State(
            original: shopeeOrder,
            id: UUID(0),
            currentDate: TestEnvironment.fixedNow
        )
        let request = LookupAdditionRequest(
            id: UUID(0),
            kind: .paymentMethod,
            name: "街口支付",
            flags: .none,
            orderSourceName: "蝦皮"
        )

        // When
        state.applyAddedOption(request, catalog: catalog)

        // Then
        #expect(state.draft.paymentMethod == "街口支付")
        #expect(
            state.draft.feeEntries == [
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
        )
    }

    // spectra-scenario: order-fee-items / Switching between sources
    /// 驗證新增訂單來源後，新來源不接受原付款方式，付款方式清空並移除付款方式帶入的費用，包材費保留且要求重新選擇付款方式
    @Test
    func applyAddedOption_新增訂單來源_付款方式清空並移除付款方式帶入的費用() {
        // Given
        let catalog = LookupCatalog(
            orderSourceInfos: [
                OrderSourceInfo.fixture(name: "新來源"),
                OrderSourceInfo.fixture(
                    name: "蝦皮",
                    acceptedPaymentMethods: [
                        AcceptedPaymentMethod(paymentMethodName: "信用卡", fees: []),
                    ]
                ),
            ],
            paymentMethods: [PaymentMethodInfo(name: "信用卡", flags: .none)]
        )
        var state = OrderEditFeature.State(
            original: shopeeOrder,
            id: UUID(0),
            currentDate: TestEnvironment.fixedNow
        )
        let request = LookupAdditionRequest(
            id: UUID(0),
            kind: .orderSource,
            name: "新來源",
            flags: .none
        )

        // When
        state.applyAddedOption(request, catalog: catalog)

        // Then
        #expect(state.draft.orderSource == "新來源")
        #expect(state.draft.paymentMethod == "")
        #expect(
            state.draft.feeEntries == [
                OrderFeeEntry.fixture(
                    name: "包材費",
                    calculation: .fixedAmount,
                    value: Decimal.literal("30")
                ),
            ]
        )
        #expect(state.shouldReselectPaymentMethod)
        #expect(state.pickers.options.orderSources.contains("新來源"))
    }
}

// MARK: - Nested Types

extension OrderEditOptionsTests {

    /// 只包含以名稱新增的三種選項，付款方式由主檔目錄整份替換
    enum NameOptionKind: Sendable {

        /// 訂單來源
        case orderSource

        /// 商品類別
        case category

        /// 對帳狀態
        case reconciliationStatus

        /// 新增請求使用的主檔種類
        var lookupKind: LookupKind {
            switch self {
            case .orderSource:
                .orderSource

            case .category:
                .category

            case .reconciliationStatus:
                .reconciliationStatus
            }
        }
    }

    /// 名稱選項的新增輸入與預期排序
    struct NameAdditionCase: Sendable {

        /// 訂單來源、商品類別或對帳狀態
        let kind: NameOptionKind

        /// 新增或重複的名稱
        let name: String

        /// 去重與自然排序後的名稱
        let expectedNames: [String]
    }
}
