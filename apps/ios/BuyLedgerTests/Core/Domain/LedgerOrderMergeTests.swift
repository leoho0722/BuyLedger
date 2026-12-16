//
//  LedgerOrderMergeTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/6/6.
//

import Foundation
import Testing

@testable import BuyLedger

/// `LedgerOrder.merged(with:now:isCardless:)` 的單元測試，涵蓋合併後訂單的金額、費率、費用、備註、付款方式與品項規則
struct LedgerOrderMergeTests {

    // MARK: - Properties

    /// 固定的合併當下時間
    private let mergeDate = Date(timeIntervalSince1970: 1_777_000_000)

    // spectra-scenario: order-merge / Amount fields are summed
    /// 驗證主副金額欄位合併時各自加總
    @Test
    func merged_主副金額欄位_各項加總() {
        // Given
        let primary = makeOrder(
            id: "P",
            chargedAmount: 1_000,
            itemCost: 600,
            domesticShipping: 60,
            internationalShipping: 100,
            foreignDomesticShipping: 30,
            cardlessDeductionAmount: 50,
            cardlessSupplementAmount: 20
        )
        let secondary = makeOrder(
            id: "S",
            chargedAmount: 2_000,
            itemCost: 900,
            domesticShipping: 80,
            internationalShipping: 200,
            foreignDomesticShipping: 40,
            cardlessDeductionAmount: 10,
            cardlessSupplementAmount: 5
        )

        // When
        let merged = primary.merged(with: secondary, now: mergeDate) { _ in false }

        // Then
        #expect(merged.chargedAmount == 3_000)
        #expect(merged.itemCost == 1_500)
        #expect(merged.domesticShipping == 140)
        #expect(merged.internationalShipping == 300)
        #expect(merged.foreignDomesticShipping == 70)
        #expect(merged.cardlessDeductionAmount == 60)
        #expect(merged.cardlessSupplementAmount == 25)
    }

    /// 驗證主訂單實付 1,000、費率 1.5%，副訂單實付 3,000、費率 2% 時，合併的刷卡費率依兩筆實付金額加權平均
    @Test
    func merged_主副刷卡費率_依實付金額加權平均() {
        // Given
        // 使用可精確表示的加權結果，避免循環小數造成精度差異
        let primary = makeOrder(
            id: "P",
            chargedAmount: 1_000,
            cardFeeRate: Decimal.literal("0.015")
        )
        let secondary = makeOrder(
            id: "S",
            chargedAmount: 3_000,
            cardFeeRate: Decimal.literal("0.02")
        )
        let expected = Decimal.literal("0.01875")

        // When
        let merged = primary.merged(with: secondary, now: mergeDate) { _ in false }

        // Then
        #expect(merged.cardFeeRate == expected)
    }

    /// 驗證主訂單實付 1,000、費率 1.5%，副訂單實付 2,000、費率 2% 時，合併的刷卡費率為 (15 + 40) ÷ 3,000，約 1.83%
    @Test
    func merged_加權結果為循環小數_等於加權手續費除以實付合計() {
        // Given
        let primary = makeOrder(
            id: "P",
            chargedAmount: 1_000,
            cardFeeRate: Decimal.literal("0.015")
        )
        let secondary = makeOrder(
            id: "S",
            chargedAmount: 2_000,
            cardFeeRate: Decimal.literal("0.02")
        )
        let expected = Decimal.literal("55") / Decimal.literal("3000")

        // When
        let merged = primary.merged(with: secondary, now: mergeDate) { _ in false }

        // Then
        #expect(merged.cardFeeRate == expected)
    }

    /// 驗證副訂單實付為零時，其 3% 刷卡費率不影響合併結果，仍沿用主訂單的 1.5%
    @Test
    func merged_副訂單實付為零_費率沿用主訂單() {
        // Given
        let primary = makeOrder(
            id: "P",
            chargedAmount: 1_000,
            cardFeeRate: Decimal.literal("0.015")
        )
        let secondary = makeOrder(id: "S", chargedAmount: 0, cardFeeRate: Decimal.literal("0.03"))

        // When
        let merged = primary.merged(with: secondary, now: mergeDate) { _ in false }

        // Then
        #expect(merged.cardFeeRate == Decimal.literal("0.015"))
    }

    /// 驗證主副實付皆為零時，費率沿用主訂單比例且不產生非數值
    @Test
    func merged_主副實付皆為零_費率沿用主訂單() {
        // Given
        // 兩筆實付皆為 0 時分母為 0，沿用主訂單比例、不得產生 NaN
        let primary = makeOrder(
            id: "P",
            chargedAmount: 0,
            cardFeeRate: Decimal.literal("0.015"),
            platformFeeRate: Decimal.literal("0.03"),
            paymentFeeRate: Decimal.literal("0.005")
        )
        let secondary = makeOrder(id: "S", chargedAmount: 0, cardFeeRate: Decimal.literal("0.03"))

        // When
        let merged = primary.merged(with: secondary, now: mergeDate) { _ in false }

        // Then
        #expect(merged.cardFeeRate == Decimal.literal("0.015"))
        #expect(merged.platformFeeRate == Decimal.literal("0.03"))
        #expect(merged.paymentFeeRate == Decimal.literal("0.005"))
    }

    // spectra-scenario: order-merge / Categories and campaigns take the ordered union
    /// 驗證商品類別與開團名稱依主訂單在前的順序取聯集
    @Test
    func merged_主副商品類別與開團_依序取聯集() {
        // Given
        let primary = makeOrder(id: "P", categories: ["beauty"], campaignNames: ["May-JP"])
        let secondary = makeOrder(
            id: "S",
            categories: ["snacks", "beauty"],
            campaignNames: ["June-KR"]
        )

        // When
        let merged = primary.merged(with: secondary, now: mergeDate) { _ in false }

        // Then
        #expect(merged.categories == ["beauty", "snacks"])
        #expect(merged.campaignNames == ["May-JP", "June-KR"])
    }

    // spectra-scenario: order-merge / Notes join with a dash separator line
    // spectra-scenario: order-merge / Notes join with a dash separator line / notes composition
    /// 驗證主副訂單備註依規則合併：兩邊都有備註時以分隔線串接，只有一邊有備註時沿用該邊
    ///
    /// - Parameter scenario: 主訂單與副訂單的備註，以及預期的合併結果
    @Test(arguments: [
        NotesCase(primaryNotes: "急件", secondaryNotes: "含贈品", expected: "急件\n----------\n含贈品"),
        NotesCase(primaryNotes: "急件", secondaryNotes: "", expected: "急件"),
        NotesCase(primaryNotes: "", secondaryNotes: "含贈品", expected: "含贈品"),
        NotesCase(primaryNotes: "", secondaryNotes: "", expected: ""),
    ])
    func merged_主副備註組合_依規則合併(scenario: NotesCase) {
        // Given
        let primary = makeOrder(id: "P", notes: scenario.primaryNotes)
        let secondary = makeOrder(id: "S", notes: scenario.secondaryNotes)

        // When
        let merged = primary.merged(with: secondary, now: mergeDate) { _ in false }

        // Then
        #expect(merged.notes == scenario.expected)
    }

    // spectra-scenario: order-merge / Cardless payment method wins on conflict
    /// 驗證主訂單為信用卡、副訂單為無卡付款的全家好開店時，付款方式與對帳狀態都取副訂單
    @Test
    func merged_僅副訂單為無卡_付款資訊取副訂單() {
        // Given
        let primary = makeOrder(
            id: "P",
            paymentMethod: "信用卡",
            reconciliationStatus: "",
            isCashOnDelivery: false
        )
        let secondary = makeOrder(
            id: "S",
            paymentMethod: "全家好開店",
            reconciliationStatus: "待對帳",
            isCashOnDelivery: true
        )

        // When
        let merged = primary.merged(with: secondary, now: mergeDate) { $0 == "全家好開店" }

        // Then
        #expect(merged.paymentMethod == "全家好開店")
        #expect(merged.reconciliationStatus == "待對帳")
    }

    /// 驗證兩筆訂單都使用信用卡時，合併付款方式仍為信用卡，對帳狀態取主訂單的「主對帳」
    @Test
    func merged_付款方式相同_取該值且對帳狀態隨主訂單() {
        // Given
        let primary = makeOrder(id: "P", paymentMethod: "信用卡", reconciliationStatus: "主對帳")
        let secondary = makeOrder(id: "S", paymentMethod: "信用卡", reconciliationStatus: "副對帳")

        // When
        let merged = primary.merged(with: secondary, now: mergeDate) { _ in false }

        // Then
        #expect(merged.paymentMethod == "信用卡")
        #expect(merged.reconciliationStatus == "主對帳")
    }

    /// 驗證信用卡與銀行轉帳都判定為非無卡付款時，合併付款方式保留主訂單的信用卡
    @Test
    func merged_付款方式不同且皆非無卡_取主訂單付款方式() {
        // Given
        let primary = makeOrder(id: "P", paymentMethod: "信用卡")
        let secondary = makeOrder(id: "S", paymentMethod: "銀行轉帳")

        // When
        let merged = primary.merged(with: secondary, now: mergeDate) { _ in false }

        // Then
        #expect(merged.paymentMethod == "信用卡")
    }

    /// 驗證主副訂單皆為無卡且付款方式不同時，仍保留主訂單的全家好開店付款方式
    @Test
    func merged_兩筆皆無卡且不同_仍取主訂單付款方式() {
        // Given
        let primary = makeOrder(id: "P", paymentMethod: "全家好開店")
        let secondary = makeOrder(id: "S", paymentMethod: "7-11 賣貨便")

        // When
        let merged = primary.merged(with: secondary, now: mergeDate) { _ in true }

        // Then
        #expect(merged.paymentMethod == "全家好開店")
    }

    /// 驗證合併結果沿用主訂單的客戶、來源、幣別與狀態，日期為合併當下時間
    @Test
    func merged_沿用主訂單欄位_日期為合併當下() {
        // Given
        let primary = makeOrder(id: "P", status: .shipping, paymentReceiptStatus: .received)
        let secondary = makeOrder(
            id: "S",
            status: .purchased,
            paymentReceiptStatus: .pending,
            customerName: "另一位客戶",
            orderSource: "Instagram",
            currency: .twd
        )

        // When
        let merged = primary.merged(with: secondary, now: mergeDate) { _ in false }

        // Then
        #expect(merged.customer == primary.customer)
        #expect(merged.orderSource == primary.orderSource)
        #expect(merged.status == .shipping)
        #expect(merged.currency == primary.currency)
        #expect(merged.paymentReceiptStatus == .received)
        #expect(merged.date == mergeDate)
        #expect(merged.mergedSourceIDs == ["P", "S"])
    }

    /// 驗證品項與照片依主訂單在前的順序串接
    @Test
    func merged_品項與照片_主訂單在前串接() {
        // Given
        let photoP = Data([0x01])
        let photoS1 = Data([0x02])
        let photoS2 = Data([0x03])
        let primary = makeOrder(
            id: "P",
            items: [LedgerOrderItem(name: "主商品", quantity: 1, unitPrice: 100)],
            photos: [photoP]
        )
        let secondary = makeOrder(
            id: "S",
            items: [LedgerOrderItem(name: "副商品", quantity: 2, unitPrice: 200)],
            photos: [photoS1, photoS2]
        )

        // When
        let merged = primary.merged(with: secondary, now: mergeDate) { _ in false }

        // Then
        #expect(merged.items.map(\.name) == ["主商品", "副商品"])
        #expect(merged.photos == [photoP, photoS1, photoS2])
    }

    // spectra-scenario: order-merge / Fee entries merge by name
    // spectra-scenario: order-merge / Fee entries merge by name / fee entry merge
    /// 驗證同名固定金額費用，主副各 30 時合併為 60
    @Test
    func merged_同名固定金額費用_數值相加() {
        // Given
        let primary = makeOrder(
            id: "P",
            feeEntries: [OrderFeeEntry.fixture(name: "包材費", calculation: .fixedAmount, value: 30)]
        )
        let secondary = makeOrder(
            id: "S",
            feeEntries: [OrderFeeEntry.fixture(name: "包材費", calculation: .fixedAmount, value: 30)]
        )

        // When
        let merged = primary.merged(with: secondary, now: mergeDate) { _ in false }

        // Then
        #expect(merged.feeEntries.map(\.value) == [60])
    }

    // spectra-scenario: order-merge / Fee entries merge by name
    // spectra-scenario: order-merge / Fee entries merge by name / fee entry merge
    /// 驗證同名比例費用依收款金額加權平均，收款 1,000 與 500 的費率 5% 與 4% 合併為 (50 + 20) ÷ 1,500
    @Test
    func merged_同名比例費用_依收款金額加權平均() {
        // Given
        let primary = makeOrder(
            id: "P",
            chargedAmount: 1_000,
            feeEntries: [OrderFeeEntry.fixture(name: "平台手續費", value: Decimal.literal("0.05"))]
        )
        let secondary = makeOrder(
            id: "S",
            chargedAmount: 500,
            feeEntries: [OrderFeeEntry.fixture(name: "平台手續費", value: Decimal.literal("0.04"))]
        )
        let expected = Decimal.literal("70") / Decimal.literal("1500")

        // When
        let merged = primary.merged(with: secondary, now: mergeDate) { _ in false }

        // Then
        #expect(merged.feeEntries.map(\.value) == [expected])
    }

    // spectra-scenario: order-merge / Fee entries merge by name
    // spectra-scenario: order-merge / Fee entries merge by name / fee entry merge
    /// 驗證只有主訂單有的比例費用，副訂單收款 500 仍計入加權分母，合併為 10 ÷ 1,500
    @Test
    func merged_比例費用只有主訂單有_副訂單收款金額仍參與加權() {
        // Given
        let primary = makeOrder(
            id: "P",
            chargedAmount: 1_000,
            feeEntries: [OrderFeeEntry.fixture(name: "超商代收", value: Decimal.literal("0.01"))]
        )
        let secondary = makeOrder(id: "S", chargedAmount: 500)
        let expected = Decimal.literal("10") / Decimal.literal("1500")

        // When
        let merged = primary.merged(with: secondary, now: mergeDate) { _ in false }

        // Then
        #expect(merged.feeEntries.map(\.value) == [expected])
    }

    // spectra-scenario: order-merge / Fee entries merge by name
    /// 驗證只有副訂單有的比例費用，權重取副訂單自己的收款金額：主訂單收款 1,500、副訂單收款 500 且費率 4%，合併為 20 ÷ 2,000，即 0.01
    @Test
    func merged_比例費用只有副訂單有_權重取副訂單自己的收款金額() {
        // Given
        let primary = makeOrder(id: "P", chargedAmount: 1_500)
        let secondary = makeOrder(
            id: "S",
            chargedAmount: 500,
            feeEntries: [OrderFeeEntry.fixture(name: "超商代收", value: Decimal.literal("0.04"))]
        )

        // When
        let merged = primary.merged(with: secondary, now: mergeDate) { _ in false }

        // Then
        #expect(merged.feeEntries.map(\.value) == [Decimal.literal("0.01")])
    }

    // spectra-scenario: order-merge / Fee entries merge by name
    // spectra-scenario: order-merge / Fee entries merge by name / fee entry merge
    /// 驗證比例基準為國外刷卡支付金額時，主副依商品成本加來源國運費加權，合併為 0.018
    @Test
    func merged_同名刷卡費用_依國外刷卡支付金額加權平均() {
        // Given
        let primaryFee = OrderFeeEntry.fixture(
            name: "刷卡手續費",
            rateBase: .foreignCardPayment,
            value: Decimal.literal("0.015")
        )
        let secondaryFee = OrderFeeEntry.fixture(
            name: "刷卡手續費",
            rateBase: .foreignCardPayment,
            value: Decimal.literal("0.02")
        )
        let primary = makeOrder(
            id: "P",
            itemCost: 500,
            foreignDomesticShipping: 100,
            feeEntries: [primaryFee]
        )
        let secondary = makeOrder(
            id: "S",
            itemCost: 800,
            foreignDomesticShipping: 100,
            feeEntries: [secondaryFee]
        )

        // When
        let merged = primary.merged(with: secondary, now: mergeDate) { _ in false }

        // Then
        #expect(merged.feeEntries.map(\.value) == [Decimal.literal("0.018")])
    }

    // spectra-scenario: order-merge / Fee entries merge by name
    // spectra-scenario: order-merge / Fee entries merge by name / fee entry merge
    /// 驗證主副收款金額皆為 0 時，同名比例費用沿用主訂單的 2%，不取副訂單的 3%
    @Test
    func merged_兩邊基準金額皆為零_沿用主訂單數值() {
        // Given
        let primary = makeOrder(
            id: "P",
            feeEntries: [OrderFeeEntry.fixture(name: "金流手續費", value: Decimal.literal("0.02"))]
        )
        let secondary = makeOrder(
            id: "S",
            feeEntries: [OrderFeeEntry.fixture(name: "金流手續費", value: Decimal.literal("0.03"))]
        )

        // When
        let merged = primary.merged(with: secondary, now: mergeDate) { _ in false }

        // Then
        #expect(merged.feeEntries.map(\.value) == [Decimal.literal("0.02")])
    }

    // spectra-scenario: order-merge / Fee entries merge by name
    // spectra-scenario: order-merge / Fee entries merge by name / fee entry merge
    /// 驗證主訂單為固定金額、副訂單為比例時，合併為不處理尾數的固定金額 40，即 30 加上副訂單收款 500 的 2%
    @Test
    func merged_主訂單為固定金額副訂單為比例_改為不處理尾數的固定金額() {
        // Given
        let primary = makeOrder(
            id: "P",
            feeEntries: [OrderFeeEntry.fixture(name: "包材費", calculation: .fixedAmount, value: 30)]
        )
        let secondary = makeOrder(
            id: "S",
            chargedAmount: 500,
            feeEntries: [OrderFeeEntry.fixture(name: "包材費", value: Decimal.literal("0.02"))]
        )

        // When
        let merged = primary.merged(with: secondary, now: mergeDate) { _ in false }

        // Then
        #expect(merged.feeEntries.map(\.calculation) == [.fixedAmount])
        #expect(merged.feeEntries.map(\.rounding) == [.unrounded])
        #expect(merged.feeEntries.map(\.value) == [40])
    }

    // spectra-scenario: order-merge / Fee entries merge by name
    /// 驗證兩邊都是比例費用但比例基準不同時，合併為不處理尾數的固定金額 90，即主訂單收款 1,000 的 5% 加上副訂單國外刷卡支付金額 400 的 10%
    @Test
    func merged_同名比例費用基準不同_改為不處理尾數的固定金額() {
        // Given
        let primary = makeOrder(
            id: "P",
            chargedAmount: 1_000,
            feeEntries: [
                OrderFeeEntry.fixture(
                    name: "平台手續費",
                    rateBase: .chargedAmount,
                    value: Decimal.literal("0.05")
                ),
            ]
        )
        let secondary = makeOrder(
            id: "S",
            chargedAmount: 500,
            itemCost: 300,
            foreignDomesticShipping: 100,
            feeEntries: [
                OrderFeeEntry.fixture(
                    name: "平台手續費",
                    rateBase: .foreignCardPayment,
                    value: Decimal.literal("0.1")
                ),
            ]
        )

        // When
        let merged = primary.merged(with: secondary, now: mergeDate) { _ in false }

        // Then
        #expect(merged.feeEntries.map(\.calculation) == [.fixedAmount])
        #expect(merged.feeEntries.map(\.rounding) == [.unrounded])
        #expect(merged.feeEntries.map(\.value) == [90])
    }

    // spectra-scenario: order-merge / Fee entries merge by name
    /// 驗證兩邊都是比例費用但尾數處理不同時，合併為不處理尾數的固定金額 44，即主訂單 33.3 無條件進位的 34 加上副訂單的 10
    @Test
    func merged_同名比例費用尾數處理不同_改為不處理尾數的固定金額() {
        // Given
        let primary = makeOrder(
            id: "P",
            chargedAmount: 1_000,
            feeEntries: [
                OrderFeeEntry.fixture(
                    name: "平台手續費",
                    rounding: .roundUp,
                    value: Decimal.literal("0.0333")
                ),
            ]
        )
        let secondary = makeOrder(
            id: "S",
            chargedAmount: 500,
            feeEntries: [
                OrderFeeEntry.fixture(
                    name: "平台手續費",
                    rounding: .unrounded,
                    value: Decimal.literal("0.02")
                ),
            ]
        )

        // When
        let merged = primary.merged(with: secondary, now: mergeDate) { _ in false }

        // Then
        #expect(merged.feeEntries.map(\.calculation) == [.fixedAmount])
        #expect(merged.feeEntries.map(\.rounding) == [.unrounded])
        #expect(merged.feeEntries.map(\.value) == [44])
    }

    /// 驗證費用依名稱對齊，主訂單的費用依原順序在前，其後接副訂單獨有的費用，同名費用數值相加
    @Test
    func merged_費用依名稱對齊_主訂單順序在前接副訂單獨有項目() {
        // Given
        let primary = makeOrder(
            id: "P",
            feeEntries: [
                OrderFeeEntry.fixture(name: "平台手續費", calculation: .fixedAmount, value: 10),
                OrderFeeEntry.fixture(name: "包材費", calculation: .fixedAmount, value: 20),
            ]
        )
        let secondary = makeOrder(
            id: "S",
            feeEntries: [
                OrderFeeEntry.fixture(name: "超商代收", calculation: .fixedAmount, value: 5),
                OrderFeeEntry.fixture(name: "包材費", calculation: .fixedAmount, value: 30),
                OrderFeeEntry.fixture(name: "刷卡手續費", calculation: .fixedAmount, value: 7),
            ]
        )

        // When
        let merged = primary.merged(with: secondary, now: mergeDate) { _ in false }

        // Then
        #expect(merged.feeEntries.map(\.name) == ["平台手續費", "包材費", "超商代收", "刷卡手續費"])
        #expect(merged.feeEntries.map(\.value) == [10, 50, 5, 7])
    }

    /// 驗證同名費用的來源不同時，合併後的費用沿用主訂單的來源
    @Test
    func merged_同名費用來源不同_沿用主訂單來源() {
        // Given
        let primaryFee = OrderFeeEntry.fixture(
            name: "包材費",
            calculation: .fixedAmount,
            value: 30,
            origin: .orderSource
        )
        let secondaryFee = OrderFeeEntry.fixture(
            name: "包材費",
            calculation: .fixedAmount,
            value: 30,
            origin: .paymentMethod
        )
        let primary = makeOrder(id: "P", feeEntries: [primaryFee])
        let secondary = makeOrder(id: "S", feeEntries: [secondaryFee])

        // When
        let merged = primary.merged(with: secondary, now: mergeDate) { _ in false }

        // Then
        #expect(merged.feeEntries.map(\.origin) == [.orderSource])
    }

    /// 驗證主副訂單都沒有費用時，合併後的費用清單為空
    @Test
    func merged_兩邊皆無費用_費用清單為空() {
        // Given
        let primary = makeOrder(id: "P")
        let secondary = makeOrder(id: "S")

        // When
        let merged = primary.merged(with: secondary, now: mergeDate) { _ in false }

        // Then
        #expect(merged.feeEntries.isEmpty)
    }
}

// MARK: - Nested Types

extension LedgerOrderMergeTests {

    /// 備註合併的測試案例：主副訂單備註與預期的合併結果
    struct NotesCase: Sendable {

        /// 主訂單的備註
        let primaryNotes: String

        /// 副訂單的備註
        let secondaryNotes: String

        /// 預期合併後的備註
        let expected: String
    }
}

// MARK: - Private Method

private extension LedgerOrderMergeTests {

    /// 建立測試訂單；未指定的欄位使用中性預設值
    ///
    /// - Parameters:
    ///   - id: 訂單識別值
    ///   - status: 訂單狀態
    ///   - chargedAmount: 客戶實付金額
    ///   - itemCost: 商品成本
    ///   - domesticShipping: 國內運費
    ///   - internationalShipping: 國際運費
    ///   - foreignDomesticShipping: 國外境內運費
    ///   - cardFeeRate: 刷卡費率
    ///   - platformFeeRate: 平台費率
    ///   - paymentFeeRate: 付款費率
    ///   - cardlessDeductionAmount: 無卡折抵金額
    ///   - cardlessSupplementAmount: 無卡補收金額
    ///   - categories: 商品類別
    ///   - campaignNames: 開團名稱
    ///   - paymentMethod: 付款方式
    ///   - reconciliationStatus: 對帳狀態
    ///   - notes: 備註
    ///   - paymentReceiptStatus: 付款收據狀態
    ///   - isCashOnDelivery: 是否為貨到付款
    ///   - customerName: 客戶名稱
    ///   - orderSource: 訂單來源
    ///   - currency: 幣別
    ///   - items: 訂單品項
    ///   - photos: 訂單照片
    ///   - feeEntries: 費用清單
    /// - Returns: 建立的測試訂單
    func makeOrder(
        id: String,
        status: OrderStatus = .purchased,
        chargedAmount: Decimal = 0,
        itemCost: Decimal = 0,
        domesticShipping: Decimal = 0,
        internationalShipping: Decimal = 0,
        foreignDomesticShipping: Decimal = 0,
        cardFeeRate: Decimal = 0,
        platformFeeRate: Decimal = 0,
        paymentFeeRate: Decimal = 0,
        cardlessDeductionAmount: Decimal = 0,
        cardlessSupplementAmount: Decimal = 0,
        categories: [String] = ["美妝"],
        campaignNames: [String] = [],
        paymentMethod: String = "信用卡",
        reconciliationStatus: String = "",
        notes: String = "",
        paymentReceiptStatus: PaymentReceiptStatus = .pending,
        isCashOnDelivery: Bool = false,
        customerName: String = "同一位客戶",
        orderSource: String = "蝦皮",
        currency: CurrencyCode = .jpy,
        items: [LedgerOrderItem] = [],
        photos: [Data] = [],
        feeEntries: [OrderFeeEntry] = []
    ) -> LedgerOrder {
        LedgerOrder(
            id: id,
            customer: LedgerCustomer(name: customerName, initials: "SC", tier: .regular),
            status: status,
            currency: currency,
            date: Date(timeIntervalSince1970: 1_770_000_000),
            items: items,
            itemCost: itemCost,
            domesticShipping: domesticShipping,
            internationalShipping: internationalShipping,
            foreignDomesticShipping: foreignDomesticShipping,
            cardFeeRate: cardFeeRate,
            platformFeeRate: platformFeeRate,
            paymentFeeRate: paymentFeeRate,
            chargedAmount: chargedAmount,
            cardlessDeductionAmount: cardlessDeductionAmount,
            cardlessSupplementAmount: cardlessSupplementAmount,
            orderSource: orderSource,
            categories: categories,
            paymentMethod: paymentMethod,
            notes: notes,
            reconciliationStatus: reconciliationStatus,
            campaignNames: campaignNames,
            paymentReceiptStatus: paymentReceiptStatus,
            isCashOnDelivery: isCashOnDelivery,
            photos: photos,
            mergedSourceIDs: [],
            feeEntries: feeEntries
        )
    }
}
