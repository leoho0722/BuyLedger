//
//  OrderCalculationTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/5/1.
//

import Foundation
import Testing

@testable import BuyLedger

/// `OrderSummary` 的單元測試，涵蓋費用、運費、無卡金額、毛利率與成本明細的計算
struct OrderCalculationTests {

    // MARK: - Properties

    /// 規格範例的三筆比例費用：刷卡手續費以國外刷卡支付金額為基準，平台與金流手續費以收款金額為基準
    private let exampleFeeEntries = [
        OrderFeeEntry(
            name: "刷卡手續費",
            calculation: .rate,
            rateBase: .foreignCardPayment,
            rounding: .unrounded,
            value: Decimal.literal("0.015"),
            origin: .other
        ),
        OrderFeeEntry(
            name: "平台手續費",
            calculation: .rate,
            rateBase: .chargedAmount,
            rounding: .roundUp,
            value: Decimal.literal("0.05"),
            origin: .orderSource
        ),
        OrderFeeEntry(
            name: "金流手續費",
            calculation: .rate,
            rateBase: .chargedAmount,
            rounding: .unrounded,
            value: Decimal.literal("0.02"),
            origin: .paymentMethod
        ),
    ]

    // spectra-scenario: order-financial-formula / Existing orders are recomputed with this formula
    /// 驗證含刷卡手續費與運費的訂單，運費計入總成本，刷卡手續費以國外刷卡支付金額 8,892 為基準算出 133.38，總成本 9,425.38、獲利 2,374.62
    ///
    /// - Note: 即規格「adaptive-layout」範例的訂單 BL-2604-018，詳情摘要顯示總收款 11,800、成本 9,425、獲利 +2,375
    /// - Note: 毛利率約 0.201239，以上下界驗證，避免十進位除法最後一位的進位差異
    @Test
    func init_含刷卡手續費與運費_運費計入成本並以國外刷卡支付金額計費() {
        // Given
        let order = LedgerOrder.fixture(
            id: "BL-2604-018",
            itemCost: 8_892,
            domesticShipping: 80,
            internationalShipping: 320,
            cardFeeRate: Decimal.literal("0.015"),
            chargedAmount: 11_800
        )

        // When
        let summary = OrderSummary(order: order)

        // Then
        #expect(summary.revenue == 11_800)
        #expect(summary.shippingCost == 400)
        #expect(summary.fees == Decimal.literal("133.38"))
        #expect(summary.totalCost == Decimal.literal("9425.38"))
        #expect(summary.profit == Decimal.literal("2374.62"))
        #expect(summary.margin > Decimal.literal("0.20123898"))
        #expect(summary.margin < Decimal.literal("0.20123899"))
    }

    /// 驗證平台手續費的小數部分無條件進位，手續費 30.03 進為 31，總成本與毛利隨之計算
    @Test
    func init_平台手續費有小數_無條件進位為整數() {
        // Given
        let order = LedgerOrder.fixture(
            id: "BL-2605-001",
            itemCost: 800,
            platformFeeRate: Decimal.literal("0.03"),
            chargedAmount: 1_001
        )

        // 1,001 乘以 0.03 為 30.03，無條件進位為 31

        // When
        let summary = OrderSummary(order: order)

        // Then
        #expect(summary.feeLines == [OrderSummary.FeeLine(name: "平台手續費", amount: 31)])
        #expect(summary.fees == 31)
        #expect(summary.totalCost == 831)
        #expect(summary.profit == 170)
    }

    /// 驗證刷卡、平台與金流三種費用各依自己的基準算出明細，刷卡以國外刷卡支付金額 6,000、其餘以收款 10,000 為基準，合計 340
    @Test
    func init_三種費用同時存在_明細依各自基準算出且加總等於費用合計() {
        // Given
        let order = LedgerOrder.fixture(
            id: "BL-FEE-001",
            itemCost: 6_000,
            cardFeeRate: Decimal.literal("0.015"),
            platformFeeRate: Decimal.literal("0.02"),
            paymentFeeRate: Decimal.literal("0.005"),
            chargedAmount: 10_000
        )

        // 刷卡 6,000 × 0.015 為 90，平台 10,000 × 0.02 為 200，金流 10,000 × 0.005 為 50

        // When
        let summary = OrderSummary(order: order)

        // Then
        #expect(
            summary.feeLines == [
                OrderSummary.FeeLine(name: "刷卡手續費", amount: 90),
                OrderSummary.FeeLine(name: "平台手續費", amount: 200),
                OrderSummary.FeeLine(name: "金流手續費", amount: 50),
            ]
        )
        #expect(summary.fees == 340)
    }

    /// 驗證無卡補款與折抵會調整營收與毛利，營收為 10,300、毛利為 4,300
    @Test
    func init_含無卡補款與折抵_營收與毛利反映調整金額() {
        // Given
        let expectedMargin = Decimal.literal("0.41747572815533980582524271844660194174")
        // 補款 500、折抵 200 後 `revenue` 應為 10,300，手續費仍按 `chargedAmount` 計算
        let order = LedgerOrder(
            id: "BL-CARDLESS-001",
            customer: LedgerCustomer(name: "無卡測試", initials: "CL", tier: .regular),
            status: .delivered,
            currency: .twd,
            date: Date(timeIntervalSince1970: 1_777_145_600),
            items: [LedgerOrderItem(name: "測試商品", quantity: 1, unitPrice: 10_000)],
            itemCost: Decimal(6_000),
            domesticShipping: 0,
            internationalShipping: 0,
            foreignDomesticShipping: 0,
            cardFeeRate: 0,
            platformFeeRate: 0,
            paymentFeeRate: 0,
            chargedAmount: Decimal(10_000),
            cardlessDeductionAmount: Decimal(200),
            cardlessSupplementAmount: Decimal(500),
            orderSource: "",
            categories: ["測試"],
            paymentMethod: "無卡存款",
            notes: "",
            reconciliationStatus: "",
            campaignNames: [],
            paymentReceiptStatus: .pending,
            isCashOnDelivery: false,
            photos: [],
            mergedSourceIDs: []
        )

        // When
        let summary = OrderSummary(order: order)

        // Then
        #expect(summary.revenue == 10_300)
        #expect(summary.fees == 0)
        #expect(summary.totalCost == 6_000)
        #expect(summary.profit == 4_300)
        #expect(summary.margin == expectedMargin)
    }

    /// 驗證無卡折抵不影響收款基準的費用，費用仍以實付金額 10,000 計算為 150
    @Test
    func init_含無卡折抵_收款基準的費用仍以實付金額計算() {
        // Given
        // 折抵不應影響費用的基準，收款基準的費用仍以 `chargedAmount` 計算
        let order = LedgerOrder.fixture(
            id: "BL-CARDLESS-002",
            paymentFeeRate: Decimal.literal("0.015"),
            chargedAmount: 10_000,
            cardlessDeductionAmount: 2_000,
            paymentMethod: "orders.detail.label.cardless"
        )

        // 費用 10,000 乘以 0.015 等於 150，以 `chargedAmount` 為基準，不是 `revenue`

        // When
        let summary = OrderSummary(order: order)

        // Then
        #expect(summary.fees == 150)
        // `revenue` 8,000、`totalCost` 150、`profit` 7,850
        #expect(summary.revenue == 8_000)
        #expect(summary.totalCost == 150)
        #expect(summary.profit == 7_850)
    }

    /// 驗證報價單未收款時，營收與毛利率為零，商品成本與國際運費 850 都計入總成本 14,578
    @Test
    func init_報價單未收款_營收為零且毛利率為零() {
        // Given
        let order = LedgerOrder.fixture(
            id: "BL-2604-015",
            status: .quoting,
            itemCost: 13_728,
            internationalShipping: 850,
            chargedAmount: 0
        )

        // 國際運費 850 一律計入成本，總成本為商品成本 13,728 加 850

        // When
        let summary = OrderSummary(order: order)

        // Then
        #expect(summary.revenue == 0)
        #expect(summary.fees == 0)
        #expect(summary.totalCost == 14_578)
        #expect(summary.profit == -14_578)
        #expect(summary.margin == 0)
    }

    /// 驗證訂單有舊費率欄位值但費用清單為空時，舊費率不參與計算，費用為零
    @Test
    func init_舊費率欄位有值但費用清單為空_舊費率不計入費用() {
        // Given
        let order = LedgerOrder.fixture(
            itemCost: 1_000,
            cardFeeRate: Decimal.literal("0.015"),
            platformFeeRate: Decimal.literal("0.03"),
            paymentFeeRate: Decimal.literal("0.02"),
            chargedAmount: 1_500,
            feeEntries: []
        )

        // When
        let summary = OrderSummary(order: order)

        // Then
        #expect(summary.feeLines.isEmpty)
        #expect(summary.fees == 0)
        #expect(summary.totalCost == 1_000)
        #expect(summary.profit == 500)
    }

    /// 驗證非貨到付款的訂單含三種運費時，運費 800 計入總成本，總成本 3,800、獲利 1,200
    @Test
    func init_含三種運費_運費計入總成本() {
        // Given
        // 國內、國際與來源國當地國內運費一律計入成本，不論付款方式
        let order = LedgerOrder.fixture(
            id: "BL-SHIP-001",
            itemCost: 3_000,
            domesticShipping: 100,
            internationalShipping: 500,
            foreignDomesticShipping: 200,
            chargedAmount: 5_000,
            paymentMethod: "信用卡",
            isCashOnDelivery: false
        )

        // 運費 800 計成本，`totalCost` 3,800、`profit` 1,200

        // When
        let summary = OrderSummary(order: order)

        // Then
        #expect(summary.fees == 0)
        #expect(summary.shippingCost == 800)
        #expect(summary.totalCost == 3_800)
        #expect(summary.profit == 1_200)
    }

    /// 驗證貨到付款時，三種運費合計 800 同樣計入總成本，與非貨到付款的結果相同
    @Test
    func init_貨到付款_三種運費計入總成本() {
        // Given
        // 貨到付款旗標不影響計算，三種運費一律計入 `totalCost`
        let order = LedgerOrder.fixture(
            id: "BL-COD-001",
            itemCost: 3_000,
            domesticShipping: 100,
            internationalShipping: 500,
            foreignDomesticShipping: 200,
            chargedAmount: 5_000,
            paymentMethod: "orders.list.label.cashDelivery",
            isCashOnDelivery: true
        )

        // 貨到付款的運費 800 計入成本，`profit` 為 1,200

        // When
        let summary = OrderSummary(order: order)

        // Then
        #expect(summary.fees == 0)
        #expect(summary.shippingCost == 800)
        #expect(summary.totalCost == 3_800)
        #expect(summary.profit == 1_200)
        #expect(summary.margin == Decimal.literal("0.24"))
    }

    // spectra-scenario: lookup-management / Correcting the cash-on-delivery flag no longer changes profit
    /// 驗證付款方式改為貨到付款後，訂單記下旗標，但三種運費 825 本來就計入，總成本 3,825 與獲利 1,175 不變
    @Test
    func applyingPaymentMethodFlags_改為貨到付款_記下旗標且總成本與獲利不變() {
        // Given
        // 三種運費都使用非零值，確認補勾旗標前後的成本相同
        let order = makePaymentFlagOrder(
            domesticShipping: 125,
            internationalShipping: 275,
            foreignDomesticShipping: 425,
            isCashOnDelivery: false
        )

        // When
        let corrected = order.applyingPaymentMethodFlags(
            PaymentMethodFlags(isCardless: false, isBankTransfer: false, isCashOnDelivery: true)
        )

        // Then
        #expect(corrected.isCashOnDelivery == true)
        #expect(order.summary.totalCost == 3_825)
        #expect(corrected.summary.totalCost == 3_825)
        #expect(order.summary.profit == 1_175)
        #expect(corrected.summary.profit == 1_175)
    }

    /// 驗證三種付款旗標全部關閉時，無卡折抵與補款歸零，對帳狀態清空
    @Test
    func applyingPaymentMethodFlags_全部旗標關閉_清空無卡金額與對帳狀態() {
        // Given
        let order = makePaymentFlagOrder(
            cardlessDeductionAmount: 750,
            cardlessSupplementAmount: 250,
            reconciliationStatus: " 待對帳 ",
            isCardless: true
        )

        // When
        let corrected = order.applyingPaymentMethodFlags(.none)

        // Then
        #expect(corrected.cardlessDeductionAmount == 0)
        #expect(corrected.cardlessSupplementAmount == 0)
        #expect(corrected.reconciliationStatus == "")
    }

    /// 驗證改為銀行轉帳時保留對帳狀態，並去除前後空白
    @Test
    func applyingPaymentMethodFlags_改為銀行轉帳_保留對帳狀態() {
        // Given
        let order = makePaymentFlagOrder(reconciliationStatus: " 待對帳 ")

        // When
        let corrected = order.applyingPaymentMethodFlags(
            PaymentMethodFlags(isCardless: false, isBankTransfer: true, isCashOnDelivery: false)
        )

        // Then
        #expect(corrected.reconciliationStatus == "待對帳")
    }

    /// 驗證改為無卡時，折抵金額上限為實付金額，超過部分不計入折抵
    @Test
    func applyingPaymentMethodFlags_改為無卡且折抵超過實付_折抵上限為實付金額() {
        // Given
        let order = makePaymentFlagOrder(
            chargedAmount: 1_000,
            cardlessDeductionAmount: 1_500,
            isCardless: false
        )

        // When
        let corrected = order.applyingPaymentMethodFlags(
            PaymentMethodFlags(isCardless: true, isBankTransfer: false, isCashOnDelivery: false)
        )

        // Then
        #expect(corrected.cardlessDeductionAmount == 1_000)
        #expect(corrected.summary.revenue == 0)
    }

    // spectra-scenario: order-financial-formula / A non-cash-on-delivery order counts its shipping
    /// 驗證以原始值建立且沒有費用時，三種運費都計入總成本，總成本 1,160、獲利 340
    @Test
    func init_原始值含運費且無費用_運費計入總成本() {
        // Given

        // When
        let summary = OrderSummary(
            itemCost: 1_000,
            domesticShipping: 60,
            internationalShipping: 100,
            foreignDomesticShipping: 0,
            chargedAmount: 1_500,
            cardlessSupplementAmount: 0,
            cardlessDeductionAmount: 0,
            feeEntries: []
        )

        // Then
        #expect(summary.totalCost == 1_160)
        #expect(summary.profit == 340)
    }

    // spectra-scenario: order-financial-formula / Fee entries add to the total cost
    /// 驗證三筆比例費用依各自的基準與尾數處理算出 15、89、35.4，總成本 1,299.4、獲利 470.6，並列出明細
    @Test
    func init_原始值含三筆比例費用_費用金額計入總成本並列出明細() {
        // Given

        // When
        let summary = OrderSummary(
            itemCost: 1_000,
            domesticShipping: 60,
            internationalShipping: 100,
            foreignDomesticShipping: 0,
            chargedAmount: 1_770,
            cardlessSupplementAmount: 0,
            cardlessDeductionAmount: 0,
            feeEntries: exampleFeeEntries
        )

        // Then
        #expect(summary.itemCost == 1_000)
        #expect(summary.domesticShipping == 60)
        #expect(summary.internationalShipping == 100)
        #expect(summary.foreignDomesticShipping == 0)
        #expect(summary.shippingCost == 160)
        #expect(
            summary.feeLines == [
                OrderSummary.FeeLine(name: "刷卡手續費", amount: 15),
                OrderSummary.FeeLine(name: "平台手續費", amount: 89),
                OrderSummary.FeeLine(name: "金流手續費", amount: Decimal.literal("35.4")),
            ]
        )
        #expect(summary.fees == Decimal.literal("139.4"))
        #expect(summary.totalCost == Decimal.literal("1299.4"))
        #expect(summary.profit == Decimal.literal("470.6"))
    }

    /// 驗證費用清單不依名稱排序時，明細保留清單原本的順序
    @Test
    func init_原始值的費用清單非名稱順序_明細保留清單順序() {
        // Given
        let feeEntries = [
            OrderFeeEntry(
                name: "運費",
                calculation: .fixedAmount,
                rateBase: .chargedAmount,
                rounding: .unrounded,
                value: 30,
                origin: .other
            ),
            OrderFeeEntry(
                name: "包材費",
                calculation: .fixedAmount,
                rateBase: .chargedAmount,
                rounding: .unrounded,
                value: 10,
                origin: .other
            ),
        ]

        // When
        let summary = OrderSummary(
            itemCost: 0,
            domesticShipping: 0,
            internationalShipping: 0,
            foreignDomesticShipping: 0,
            chargedAmount: 0,
            cardlessSupplementAmount: 0,
            cardlessDeductionAmount: 0,
            feeEntries: feeEntries
        )

        // Then
        #expect(
            summary.feeLines == [
                OrderSummary.FeeLine(name: "運費", amount: 30),
                OrderSummary.FeeLine(name: "包材費", amount: 10),
            ]
        )
    }

    /// 驗證以原始值建立時，實收為收款加無卡補款再扣除無卡折抵，收款 10,000、補款 500、折抵 200 得 10,300
    @Test
    func init_原始值含無卡補款與折抵_實收為收款加補款減折抵() {
        // Given

        // When
        let summary = OrderSummary(
            itemCost: 6_000,
            domesticShipping: 0,
            internationalShipping: 0,
            foreignDomesticShipping: 0,
            chargedAmount: 10_000,
            cardlessSupplementAmount: 500,
            cardlessDeductionAmount: 200,
            feeEntries: []
        )

        // Then
        #expect(summary.revenue == 10_300)
        #expect(summary.totalCost == 6_000)
        #expect(summary.profit == 4_300)
    }

    /// 驗證以原始值建立時，收款基準的比例費用仍以收款 10,000 計算為 150，不受無卡折抵 2,000 影響
    @Test
    func init_原始值含無卡折抵與比例費用_費用仍以收款為基準() {
        // Given
        let feeEntries = [
            OrderFeeEntry(
                name: "金流手續費",
                calculation: .rate,
                rateBase: .chargedAmount,
                rounding: .unrounded,
                value: Decimal.literal("0.015"),
                origin: .paymentMethod
            ),
        ]

        // When
        let summary = OrderSummary(
            itemCost: 0,
            domesticShipping: 0,
            internationalShipping: 0,
            foreignDomesticShipping: 0,
            chargedAmount: 10_000,
            cardlessSupplementAmount: 0,
            cardlessDeductionAmount: 2_000,
            feeEntries: feeEntries
        )

        // Then
        #expect(summary.fees == 150)
        #expect(summary.revenue == 8_000)
        #expect(summary.totalCost == 150)
        #expect(summary.profit == 7_850)
    }

    /// 驗證以原始值建立且收款為零時，毛利率為零，商品成本與國際運費仍計入總成本
    @Test
    func init_原始值收款為零_毛利率為零() {
        // Given

        // When
        let summary = OrderSummary(
            itemCost: 13_728,
            domesticShipping: 0,
            internationalShipping: 850,
            foreignDomesticShipping: 0,
            chargedAmount: 0,
            cardlessSupplementAmount: 0,
            cardlessDeductionAmount: 0,
            feeEntries: []
        )

        // Then
        #expect(summary.revenue == 0)
        #expect(summary.totalCost == 14_578)
        #expect(summary.profit == -14_578)
        #expect(summary.margin == 0)
    }

    /// 驗證以原始值建立且有收款時，毛利率為獲利除以實收，實收 1,000、獲利 400 得 0.4
    @Test
    func init_原始值有收款_毛利率為獲利除以實收() {
        // Given

        // When
        let summary = OrderSummary(
            itemCost: 600,
            domesticShipping: 0,
            internationalShipping: 0,
            foreignDomesticShipping: 0,
            chargedAmount: 1_000,
            cardlessSupplementAmount: 0,
            cardlessDeductionAmount: 0,
            feeEntries: []
        )

        // Then
        #expect(summary.profit == 400)
        #expect(summary.margin == Decimal.literal("0.4"))
    }

    /// 驗證由訂單建立時，商品成本、三種運費與逐筆費用的明細依訂單欄位與費用清單算出，與付款方式無關
    @Test
    func init_訂單含費用清單_明細由訂單欄位與費用清單算出() {
        // Given
        let order = LedgerOrder.fixture(
            itemCost: 1_000,
            domesticShipping: 60,
            internationalShipping: 100,
            foreignDomesticShipping: 0,
            chargedAmount: 1_770,
            isCashOnDelivery: false,
            feeEntries: exampleFeeEntries
        )

        // When
        let summary = OrderSummary(order: order)

        // Then
        #expect(summary.itemCost == 1_000)
        #expect(summary.domesticShipping == 60)
        #expect(summary.internationalShipping == 100)
        #expect(summary.foreignDomesticShipping == 0)
        #expect(summary.shippingCost == 160)
        #expect(
            summary.feeLines == [
                OrderSummary.FeeLine(name: "刷卡手續費", amount: 15),
                OrderSummary.FeeLine(name: "平台手續費", amount: 89),
                OrderSummary.FeeLine(name: "金流手續費", amount: Decimal.literal("35.4")),
            ]
        )
    }

    /// 驗證成本明細先列四個固定區塊再列費用，費用依名稱的數字順序排列，與費用清單的原順序無關
    @Test
    func costLines_費用清單非名稱順序_固定區塊在前且費用依名稱排序() {
        // Given
        let summary = OrderSummary(
            itemCost: 100,
            domesticShipping: 11,
            internationalShipping: 22,
            foreignDomesticShipping: 33,
            chargedAmount: 0,
            cardlessSupplementAmount: 0,
            cardlessDeductionAmount: 0,
            feeEntries: [
                OrderFeeEntry.fixture(name: "手續費10", calculation: .fixedAmount, value: 10),
                OrderFeeEntry.fixture(name: "手續費2", calculation: .fixedAmount, value: 2),
                OrderFeeEntry.fixture(name: "手續費1", calculation: .fixedAmount, value: 1),
            ]
        )

        // When
        let lines = summary.costLines

        // Then
        #expect(
            lines == [
                OrderSummary.CostLine(kind: .itemCost, amount: 100),
                OrderSummary.CostLine(kind: .domesticShipping, amount: 11),
                OrderSummary.CostLine(kind: .internationalShipping, amount: 22),
                OrderSummary.CostLine(kind: .foreignDomesticShipping, amount: 33),
                OrderSummary.CostLine(kind: .fee(name: "手續費1"), amount: 1),
                OrderSummary.CostLine(kind: .fee(name: "手續費2"), amount: 2),
                OrderSummary.CostLine(kind: .fee(name: "手續費10"), amount: 10),
            ]
        )
    }

    /// 驗證費用名稱與固定區塊同名時，成本明細各列一筆，兩筆的種類與識別字串不同，金額各自保留
    @Test
    func costLines_費用名稱與固定區塊同名_種類不同且金額各自保留() {
        // Given
        let summary = OrderSummary(
            itemCost: 0,
            domesticShipping: 0,
            internationalShipping: 320,
            foreignDomesticShipping: 0,
            chargedAmount: 0,
            cardlessSupplementAmount: 0,
            cardlessDeductionAmount: 0,
            feeEntries: [OrderFeeEntry.fixture(name: "國際運費", calculation: .fixedAmount, value: 50)]
        )

        // When
        let lines = summary.costLines

        // Then
        #expect(lines.map(\.amount) == [0, 0, 320, 0, 50])
        #expect(
            lines.map(\.kind.identifier) == [
                "itemCost",
                "domesticShipping",
                "internationalShipping",
                "foreignDomesticShipping",
                "fee:國際運費",
            ]
        )
    }

    /// 驗證以規格範例建立時，成本明細各區塊的金額相加等於總成本 1,299.4
    @Test
    func costLines_規格範例_各區塊金額相加等於總成本() {
        // Given
        let summary = OrderSummary(
            itemCost: 1_000,
            domesticShipping: 60,
            internationalShipping: 100,
            foreignDomesticShipping: 0,
            chargedAmount: 1_770,
            cardlessSupplementAmount: 0,
            cardlessDeductionAmount: 0,
            feeEntries: exampleFeeEntries
        )

        // When
        let amountSum = summary.costLines.map(\.amount).reduce(0, +)

        // Then
        #expect(amountSum == Decimal.literal("1299.4"))
    }

    /// 驗證商品成本含國內與國際運費、並有刷卡與金流兩種費率時，總成本為逐項加總的 1456.5045
    ///
    /// - Note: 算式為商品成本 1390.11 (1234.56 加 66.67 加 88.88)，加刷卡手續費 41.7033
    ///   (國外刷卡支付金額 1390.11 乘以 3%)，加金流手續費 24.6912 (收款 1234.56 乘以 2%)
    @Test
    func init_含國內與國際運費及兩種費率_總成本為逐項相加() {
        // Given
        let itemPrice = Decimal.literal("1234.56")
        let domesticShipping = Decimal.literal("66.67")
        let internationalShippingTWD = Decimal.literal("88.88")
        let expectedTotalCost = Decimal.literal("1456.5045")
        let cardFeePercent: Decimal = 3
        let paymentFeePercent: Decimal = 2
        let order = LedgerOrder.fixture(
            itemCost: itemPrice + domesticShipping + internationalShippingTWD,
            cardFeeRate: cardFeePercent / 100,
            paymentFeeRate: paymentFeePercent / 100,
            chargedAmount: itemPrice
        )

        // When
        let summary = OrderSummary(order: order)
        let orderTotalCost = summary.totalCost

        // Then
        #expect(orderTotalCost == expectedTotalCost)
    }
}

// MARK: - Private Method

private extension OrderCalculationTests {

    /// 建立同時涵蓋三種付款旗標的測試訂單
    ///
    /// - Parameters:
    ///   - chargedAmount: 客戶實付金額
    ///   - itemCost: 商品成本
    ///   - domesticShipping: 國內運費
    ///   - internationalShipping: 國際運費
    ///   - foreignDomesticShipping: 國外境內運費
    ///   - cardlessDeductionAmount: 無卡折抵金額
    ///   - cardlessSupplementAmount: 無卡補收金額
    ///   - reconciliationStatus: 對帳狀態
    ///   - isCardless: 是否為無卡付款
    ///   - isCashOnDelivery: 是否為貨到付款
    /// - Returns: 建立的測試訂單
    func makePaymentFlagOrder(
        chargedAmount: Decimal = 5_000,
        itemCost: Decimal = 3_000,
        domesticShipping: Decimal = 100,
        internationalShipping: Decimal = 500,
        foreignDomesticShipping: Decimal = 200,
        cardlessDeductionAmount: Decimal = 0,
        cardlessSupplementAmount: Decimal = 0,
        reconciliationStatus: String = "",
        isCardless: Bool = false,
        isCashOnDelivery: Bool = false
    ) -> LedgerOrder {
        LedgerOrder(
            id: "BL-FLAG-001",
            customer: LedgerCustomer(name: "旗標測試", initials: "FT", tier: .regular),
            status: .delivered,
            currency: .twd,
            date: Date(timeIntervalSince1970: 1_777_145_600),
            items: [LedgerOrderItem(name: "測試商品", quantity: 1, unitPrice: 5_000)],
            itemCost: itemCost,
            domesticShipping: domesticShipping,
            internationalShipping: internationalShipping,
            foreignDomesticShipping: foreignDomesticShipping,
            cardFeeRate: 0,
            platformFeeRate: 0,
            paymentFeeRate: 0,
            chargedAmount: chargedAmount,
            cardlessDeductionAmount: cardlessDeductionAmount,
            cardlessSupplementAmount: cardlessSupplementAmount,
            orderSource: "測試來源",
            categories: ["測試"],
            paymentMethod: isCardless ? "無卡存款" : "信用卡",
            notes: "",
            reconciliationStatus: reconciliationStatus,
            campaignNames: [],
            paymentReceiptStatus: .pending,
            isCashOnDelivery: isCashOnDelivery,
            photos: [],
            mergedSourceIDs: []
        )
    }
}
