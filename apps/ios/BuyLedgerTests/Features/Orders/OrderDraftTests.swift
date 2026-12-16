//
//  OrderDraftTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/8/2.
//

import ComposableArchitecture
import Foundation
import Testing

@testable import BuyLedger

/// `OrderDraft` 的單元測試，涵蓋新訂單與既有訂單的費用帶入，以及 `resolveWriteResult` 的空白欄位回退與預設、數值夾限與正規化
struct OrderDraftTests {

    /// 驗證新訂單的草稿帶入主檔中套用於新訂單的費用項目，數值取預設值、來源為其他，沒有套用的項目不帶入
    @Test
    func init_新訂單_帶入自動帶入的費用項目() {
        // Given
        let feeItems = [
            FeeItemInfo.fixture(
                name: "刷卡手續費",
                defaultValue: Decimal.literal("0.015"),
                appliesToNewOrders: true
            ),
            FeeItemInfo.fixture(name: "包材費", calculation: .fixedAmount, defaultValue: 30),
        ]
        let expectedEntry = OrderFeeEntry.fixture(name: "刷卡手續費", value: Decimal.literal("0.015"))

        // When
        let draft = OrderDraft(
            original: nil,
            currentDate: TestEnvironment.fixedNow,
            feeItems: feeItems
        )

        // Then
        #expect(draft.feeEntries == [expectedEntry])
    }

    /// 驗證既有訂單的草稿沿用訂單存的費用，不因主檔有套用於新訂單的項目而加入
    @Test
    func init_既有訂單_沿用訂單的費用清單() {
        // Given
        let platform = OrderFeeEntry.fixture(name: "平台手續費", origin: .orderSource)
        let original = LedgerOrder.fixture(feeEntries: [platform])
        let feeItems = [FeeItemInfo.fixture(name: "刷卡手續費", appliesToNewOrders: true)]

        // When
        let draft = OrderDraft(
            original: original,
            currentDate: TestEnvironment.fixedNow,
            feeItems: feeItems
        )

        // Then
        #expect(draft.feeEntries == [platform])
    }

    /// 驗證編輯既有訂單時，草稿中空白的客戶名稱、來源、類別與付款方式都沿用原值，訂單編號也不變
    @Test
    func resolveWriteResult_編輯既有訂單欄位為空_沿用既有值() {
        // Given
        let existing = OrderDraftTestSupport.makeOrder(
            id: "BL-001",
            customerName: "老客戶",
            orderSource: "蝦皮",
            categories: ["舊類別"],
            paymentMethod: "舊付款"
        )
        var editState = OrderEditFeature.State(
            original: existing,
            id: UUID(0),
            currentDate: TestEnvironment.fixedNow
        )
        editState.draft.customerName = "   "
        editState.draft.orderSource = ""
        editState.draft.categories = []
        editState.draft.paymentMethod = ""

        // When
        let result = editState.draft.resolveWriteResult(
            original: editState.original,
            photos: editState.photos,
            mergeSourceIDs: editState.mergeSourceIDs,
            paymentMethodFlags: editState.selectedPaymentMethodFlags,
            existingOrders: [existing]
        ) {
            "unused"
        }

        // Then
        #expect(result.order.customer.name == "老客戶")
        #expect(result.order.orderSource == "蝦皮")
        #expect(result.order.categories == ["舊類別"])
        #expect(result.order.paymentMethod == "舊付款")
        #expect(result.isNewOrder == false)
        #expect(result.order.id == existing.id)
    }

    /// 驗證新建訂單時，空白的客戶、來源與類別改用預設值，付款方式則保持空白
    @Test
    func resolveWriteResult_新建訂單欄位為空_使用預設值() {
        // Given
        var editState = OrderEditFeature.State(id: UUID(0), currentDate: TestEnvironment.fixedNow)
        editState.draft.customerName = ""
        editState.draft.orderSource = ""
        editState.draft.categories = []
        editState.draft.paymentMethod = ""

        // When
        let result = editState.draft.resolveWriteResult(
            original: editState.original,
            photos: editState.photos,
            mergeSourceIDs: editState.mergeSourceIDs,
            paymentMethodFlags: editState.selectedPaymentMethodFlags,
            existingOrders: []
        ) { "GENID" }

        // Then
        #expect(result.order.customer.name == "未命名客戶")
        #expect(result.order.customer.initials == "未命")
        #expect(result.order.customer.tier == .new)
        #expect(result.order.orderSource == "未指定")
        #expect(result.order.categories == ["未分類"])
        #expect(result.order.paymentMethod == "")
        #expect(result.isNewOrder == true)
        #expect(result.order.id == "BL-DRAFT-GENID")
    }

    /// 驗證付款方式不是無卡時，無卡扣抵與補足金額歸零，對帳狀態也清空
    @Test
    func resolveWriteResult_非無卡付款_無卡金額歸零且清空對帳狀態() {
        // Given
        var editState = OrderEditFeature.State(
            id: UUID(0),
            options: OrderEditOptions(
                paymentMethods: [
                    PaymentMethodInfo(
                        name: "信用卡",
                        isCardless: false,
                        isBankTransfer: false,
                        isCashOnDelivery: false
                    ),
                ],
                calendar: TestEnvironment.fixedCalendar()
            ),
            currentDate: TestEnvironment.fixedNow
        )
        editState.draft.paymentMethod = "信用卡"
        editState.draft.cardlessDeductionAmount = 500
        editState.draft.cardlessSupplementAmount = 300
        editState.draft.reconciliationStatus = "已對帳"

        // When
        let result = editState.draft.resolveWriteResult(
            original: editState.original,
            photos: editState.photos,
            mergeSourceIDs: editState.mergeSourceIDs,
            paymentMethodFlags: editState.selectedPaymentMethodFlags,
            existingOrders: []
        ) { "GENID" }

        // Then
        #expect(result.order.cardlessDeductionAmount == 0)
        #expect(result.order.cardlessSupplementAmount == 0)
        #expect(result.order.reconciliationStatus == "")
    }

    /// 驗證付款方式為無卡時，無卡扣抵與補足金額保留草稿值，對帳狀態去除前後空白後存入
    @Test
    func resolveWriteResult_無卡付款_保留無卡金額與對帳狀態() {
        // Given
        var editState = OrderEditFeature.State(
            id: UUID(0),
            options: OrderEditOptions(
                paymentMethods: [
                    PaymentMethodInfo(
                        name: "無卡存款",
                        isCardless: true,
                        isBankTransfer: false,
                        isCashOnDelivery: false
                    ),
                ],
                calendar: TestEnvironment.fixedCalendar()
            ),
            currentDate: TestEnvironment.fixedNow
        )
        editState.draft.paymentMethod = "無卡存款"
        editState.draft.chargedAmount = 1_000
        editState.draft.cardlessDeductionAmount = 500
        editState.draft.cardlessSupplementAmount = 300
        editState.draft.reconciliationStatus = " 已對帳 "

        // When
        let result = editState.draft.resolveWriteResult(
            original: editState.original,
            photos: editState.photos,
            mergeSourceIDs: editState.mergeSourceIDs,
            paymentMethodFlags: editState.selectedPaymentMethodFlags,
            existingOrders: []
        ) { "GENID" }

        // Then
        #expect(result.order.cardlessDeductionAmount == 500)
        #expect(result.order.cardlessSupplementAmount == 300)
        #expect(result.order.reconciliationStatus == "已對帳")
    }

    /// 驗證新訂單的費用清單原樣寫入訂單，三個舊費率欄位一律寫 0
    @Test
    func resolveWriteResult_新訂單_寫入費用清單且舊費率為零() {
        // Given
        var editState = OrderEditFeature.State(id: UUID(0), currentDate: TestEnvironment.fixedNow)
        let expectedEntries = [
            OrderFeeEntry.fixture(name: "刷卡手續費", value: Decimal.literal("0.015")),
            OrderFeeEntry.fixture(name: "包材費", calculation: .fixedAmount, value: 30),
        ]
        editState.draft.feeEntries = expectedEntries

        // When
        let result = editState.draft.resolveWriteResult(
            original: editState.original,
            photos: editState.photos,
            mergeSourceIDs: editState.mergeSourceIDs,
            paymentMethodFlags: editState.selectedPaymentMethodFlags,
            existingOrders: []
        ) { "GENID" }

        // Then
        #expect(result.order.feeEntries == expectedEntries)
        #expect(result.order.cardFeeRate == 0)
        #expect(result.order.platformFeeRate == 0)
        #expect(result.order.paymentFeeRate == 0)
    }

    /// 驗證新訂單的比例費用超過上限時夾限為 1、負值夾限為 0，固定金額負值夾限為 0、大於 1 的金額不夾限
    @Test
    func resolveWriteResult_新訂單費用數值超出範圍_比例夾在零到一且固定金額不小於零() {
        // Given
        var editState = OrderEditFeature.State(id: UUID(0), currentDate: TestEnvironment.fixedNow)
        editState.draft.feeEntries = [
            OrderFeeEntry.fixture(name: "刷卡手續費", value: Decimal.literal("1.5")),
            OrderFeeEntry.fixture(name: "平台手續費", value: Decimal.literal("-0.5")),
            OrderFeeEntry.fixture(name: "包材費", calculation: .fixedAmount, value: 150),
            OrderFeeEntry.fixture(name: "標籤費", calculation: .fixedAmount, value: -30),
        ]
        let expectedEntries = [
            OrderFeeEntry.fixture(name: "刷卡手續費", value: 1),
            OrderFeeEntry.fixture(name: "平台手續費", value: 0),
            OrderFeeEntry.fixture(name: "包材費", calculation: .fixedAmount, value: 150),
            OrderFeeEntry.fixture(name: "標籤費", calculation: .fixedAmount, value: 0),
        ]

        // When
        let result = editState.draft.resolveWriteResult(
            original: editState.original,
            photos: editState.photos,
            mergeSourceIDs: editState.mergeSourceIDs,
            paymentMethodFlags: editState.selectedPaymentMethodFlags,
            existingOrders: []
        ) { "GENID" }

        // Then
        #expect(result.order.feeEntries == expectedEntries)
    }

    /// 驗證編輯既有訂單時，比例費用超出範圍一樣夾限、大於 1 的固定金額不夾限，三個舊費率欄位沿用訂單原值
    @Test
    func resolveWriteResult_既有訂單比例費用超出範圍_夾限後寫入且舊費率沿用原值() {
        // Given
        let existing = LedgerOrder.fixture(
            id: "BL-001",
            cardFeeRate: Decimal.literal("0.02"),
            platformFeeRate: Decimal.literal("0.03"),
            paymentFeeRate: Decimal.literal("0.01"),
            categories: ["美妝"],
            feeEntries: []
        )
        var editState = OrderEditFeature.State(
            original: existing,
            id: UUID(0),
            currentDate: TestEnvironment.fixedNow
        )
        editState.draft.feeEntries = [
            OrderFeeEntry.fixture(name: "刷卡手續費", value: Decimal.literal("1.5")),
            OrderFeeEntry.fixture(name: "平台手續費", value: Decimal.literal("-0.5")),
            OrderFeeEntry.fixture(name: "包材費", calculation: .fixedAmount, value: 150),
        ]
        let expectedEntries = [
            OrderFeeEntry.fixture(name: "刷卡手續費", value: 1),
            OrderFeeEntry.fixture(name: "平台手續費", value: 0),
            OrderFeeEntry.fixture(name: "包材費", calculation: .fixedAmount, value: 150),
        ]

        // When
        let result = editState.draft.resolveWriteResult(
            original: editState.original,
            photos: editState.photos,
            mergeSourceIDs: editState.mergeSourceIDs,
            paymentMethodFlags: editState.selectedPaymentMethodFlags,
            existingOrders: [existing]
        ) {
            "unused"
        }

        // Then
        #expect(result.order.feeEntries == expectedEntries)
        #expect(result.order.cardFeeRate == Decimal.literal("0.02"))
        #expect(result.order.platformFeeRate == Decimal.literal("0.03"))
        #expect(result.order.paymentFeeRate == Decimal.literal("0.01"))
    }

    /// 驗證金額欄位為負值時夾限為 0，涵蓋收款金額、商品金額與三種運費
    @Test
    func resolveWriteResult_金額為負值_夾限為零() {
        // Given
        var editState = OrderEditFeature.State(id: UUID(0), currentDate: TestEnvironment.fixedNow)
        editState.draft.chargedAmount = -100
        editState.draft.itemCost = -50
        editState.draft.domesticShipping = -10
        editState.draft.internationalShipping = -20
        editState.draft.foreignDomesticShipping = -30

        // When
        let result = editState.draft.resolveWriteResult(
            original: editState.original,
            photos: editState.photos,
            mergeSourceIDs: editState.mergeSourceIDs,
            paymentMethodFlags: editState.selectedPaymentMethodFlags,
            existingOrders: []
        ) { "GENID" }

        // Then
        #expect(result.order.chargedAmount == 0)
        #expect(result.order.itemCost == 0)
        #expect(result.order.domesticShipping == 0)
        #expect(result.order.internationalShipping == 0)
        #expect(result.order.foreignDomesticShipping == 0)
    }

    /// 驗證類別與開團名稱去除前後空白與空字串，重複的值只留第一次出現，並保留原本的順序
    @Test
    func resolveWriteResult_類別與開團名稱含空白或重複_正規化並保留順序() {
        // Given
        var editState = OrderEditFeature.State(id: UUID(0), currentDate: TestEnvironment.fixedNow)
        editState.draft.categories = [" 美妝 ", "美妝", "", "服飾"]
        editState.draft.campaignNames = ["A團", " A團 ", "", "B團"]

        // When
        let result = editState.draft.resolveWriteResult(
            original: editState.original,
            photos: editState.photos,
            mergeSourceIDs: editState.mergeSourceIDs,
            paymentMethodFlags: editState.selectedPaymentMethodFlags,
            existingOrders: []
        ) { "GENID" }

        // Then
        #expect(result.order.categories == ["美妝", "服飾"])
        #expect(result.order.campaignNames == ["A團", "B團"])
    }

    /// 驗證草稿備註只有空白時存為空字串，不沿用既有的備註
    @Test
    func resolveWriteResult_備註清空_存為空字串() {
        // Given
        let existing = OrderDraftTestSupport.makeOrder(
            id: "BL-001",
            customerName: "客戶",
            notes: "舊備註"
        )
        var editState = OrderEditFeature.State(
            original: existing,
            id: UUID(0),
            currentDate: TestEnvironment.fixedNow
        )
        editState.draft.notes = "   "

        // When
        let result = editState.draft.resolveWriteResult(
            original: editState.original,
            photos: editState.photos,
            mergeSourceIDs: editState.mergeSourceIDs,
            paymentMethodFlags: editState.selectedPaymentMethodFlags,
            existingOrders: [existing]
        ) {
            "unused"
        }

        // Then
        #expect(result.order.notes == "")
    }

    /// 驗證草稿只改動備註時，既有訂單的費用快照沿用原值，不因重建訂單而清空
    @Test
    func resolveWriteResult_編輯既有訂單並改備註_保留原訂單的費用快照() {
        // Given
        let feeEntries = [
            OrderFeeEntry(
                name: "平台手續費",
                calculation: .rate,
                rateBase: .chargedAmount,
                rounding: .roundUp,
                value: Decimal.literal("0.05"),
                origin: .orderSource
            ),
            OrderFeeEntry(
                name: "包材費",
                calculation: .fixedAmount,
                rateBase: .chargedAmount,
                rounding: .unrounded,
                value: 30,
                origin: .other
            ),
        ]
        let existing = OrderDraftTestSupport.makeOrder(id: "BL-001", customerName: "客戶")
            .rebuilt(feeEntries: feeEntries)
        var editState = OrderEditFeature.State(
            original: existing,
            id: UUID(0),
            currentDate: TestEnvironment.fixedNow
        )
        editState.draft.notes = "新備註"

        // When
        let result = editState.draft.resolveWriteResult(
            original: editState.original,
            photos: editState.photos,
            mergeSourceIDs: editState.mergeSourceIDs,
            paymentMethodFlags: editState.selectedPaymentMethodFlags,
            existingOrders: [existing]
        ) {
            "unused"
        }

        // Then
        #expect(result.order.feeEntries == feeEntries)
    }
}
