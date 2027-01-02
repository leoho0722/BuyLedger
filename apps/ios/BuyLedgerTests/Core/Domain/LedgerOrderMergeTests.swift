//
//  LedgerOrderMergeTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/6/6.
//

import Foundation
import Testing

@testable import BuyLedger

/// `LedgerOrder.merged(with:now:isCardless:)` 的單元測試，涵蓋合併後訂單的金額、費用、備註、付款方式與品項規則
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
        let primary = makeOrder(id: "P", paymentMethod: "信用卡", reconciliationStatus: "")
        let secondary = makeOrder(id: "S", paymentMethod: "全家好開店", reconciliationStatus: "待對帳")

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
            items: [LedgerOrderItem(id: UUID(1), name: "主商品", quantity: 1, unitPrice: 100)],
            photos: [photoP]
        )
        let secondary = makeOrder(
            id: "S",
            items: [LedgerOrderItem(id: UUID(2), name: "副商品", quantity: 2, unitPrice: 200)],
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
    /// 驗證同名比例費用依收款金額加權平均，收款 1,000 與 500 的費率 5% 與 4% 合併為 (50 + 20) ÷ 1,500，捨入為 4.67%
    @Test
    func merged_同名比例費用_依收款金額加權平均() {
        // Given
        let primary = makeOrder(
            id: "P",
            chargedAmount: 1_000,
            feeEntries: [OrderFeeEntry.fixture(name: "平台手續費", value: Decimal(literal: "0.05"))]
        )
        let secondary = makeOrder(
            id: "S",
            chargedAmount: 500,
            feeEntries: [OrderFeeEntry.fixture(name: "平台手續費", value: Decimal(literal: "0.04"))]
        )

        // When
        let merged = primary.merged(with: secondary, now: mergeDate) { _ in false }

        // Then
        #expect(merged.feeEntries.map(\.value) == [Decimal(literal: "0.0467")])
    }

    // spectra-scenario: order-merge / Fee entries merge by name
    // spectra-scenario: order-merge / Fee entries merge by name / fee entry merge
    /// 驗證只有主訂單有的比例費用，副訂單收款 500 仍計入加權分母，合併為 10 ÷ 1,500，捨入為 0.67%
    @Test
    func merged_比例費用只有主訂單有_副訂單收款金額仍參與加權() {
        // Given
        let primary = makeOrder(
            id: "P",
            chargedAmount: 1_000,
            feeEntries: [OrderFeeEntry.fixture(name: "超商代收", value: Decimal(literal: "0.01"))]
        )
        let secondary = makeOrder(id: "S", chargedAmount: 500)

        // When
        let merged = primary.merged(with: secondary, now: mergeDate) { _ in false }

        // Then
        #expect(merged.feeEntries.map(\.value) == [Decimal(literal: "0.0067")])
    }

    // spectra-scenario: order-merge / A merged rate is rounded like a manually entered rate
    // spectra-scenario: order-merge / Fee entries merge by name / fee entry merge
    /// 驗證加權費率除不盡時捨入到百分比兩位小數，收款 1,000 的 5% 與 2,000 的 3% 合併為 3.67%，以捨去計的費用為 110
    @Test
    func merged_加權費率除不盡_捨入到百分比兩位小數() {
        // Given
        let primaryFee = OrderFeeEntry.fixture(
            name: "代收手續費",
            rounding: .roundDown,
            value: Decimal(literal: "0.05")
        )
        let secondaryFee = OrderFeeEntry.fixture(
            name: "代收手續費",
            rounding: .roundDown,
            value: Decimal(literal: "0.03")
        )
        let primary = makeOrder(id: "P", chargedAmount: 1_000, feeEntries: [primaryFee])
        let secondary = makeOrder(id: "S", chargedAmount: 2_000, feeEntries: [secondaryFee])

        // When
        let merged = primary.merged(with: secondary, now: mergeDate) { _ in false }

        // Then
        #expect(merged.feeEntries.map(\.value) == [Decimal(literal: "0.0367")])
        #expect(merged.summary.feeLines.map(\.amount) == [110])
    }

    // spectra-scenario: order-merge / Merging two orders with the same rate keeps the fee
    // spectra-scenario: order-merge / Fee entries merge by name / fee entry merge
    /// 驗證兩筆費率同為 3.666% 時沿用原費率，不捨入為 3.67%，合併後的費用等於合併前兩筆的合計
    @Test
    func merged_同名比例費用費率相同_沿用原費率() {
        // Given
        let fee = OrderFeeEntry.fixture(name: "海外手續費", value: Decimal(literal: "0.03666"))
        let primary = makeOrder(id: "P", chargedAmount: 12_000, feeEntries: [fee])
        let secondary = makeOrder(id: "S", chargedAmount: 8_000, feeEntries: [fee])

        // When
        let merged = primary.merged(with: secondary, now: mergeDate) { _ in false }

        // Then
        #expect(merged.feeEntries.map(\.value) == [Decimal(literal: "0.03666")])
        #expect(merged.summary.fees == Decimal(literal: "733.2"))
        #expect(
            [primary, secondary].map(\.summary.fees) == [
                Decimal(literal: "439.92"),
                Decimal(literal: "293.28"),
            ]
        )
    }

    // spectra-scenario: order-merge / Fee entries merge by name / fee entry merge
    /// 驗證只有一筆有基準金額時沿用那一筆的費率，不捨入為 3.67%
    ///
    /// - Parameters:
    ///   - primaryCharged: 主訂單的收款金額
    ///   - secondaryCharged: 副訂單的收款金額
    @Test(arguments: [(Decimal(1_000), Decimal(0)), (Decimal(0), Decimal(1_000))])
    func merged_只有一筆有基準金額_沿用該筆費率(primaryCharged: Decimal, secondaryCharged: Decimal) {
        // Given
        let keptRate = Decimal(literal: "0.03666")
        let otherRate = Decimal(literal: "0.02")
        let primary = makeOrder(
            id: "P",
            chargedAmount: primaryCharged,
            feeEntries: [
                OrderFeeEntry.fixture(
                    name: "海外手續費",
                    value: primaryCharged > 0 ? keptRate : otherRate
                ),
            ]
        )
        let secondary = makeOrder(
            id: "S",
            chargedAmount: secondaryCharged,
            feeEntries: [
                OrderFeeEntry.fixture(
                    name: "海外手續費",
                    value: secondaryCharged > 0 ? keptRate : otherRate
                ),
            ]
        )

        // When
        let merged = primary.merged(with: secondary, now: mergeDate) { _ in false }

        // Then
        #expect(merged.feeEntries.map(\.value) == [keptRate])
    }

    /// 驗證只有主訂單有這筆費用、而副訂單才有基準金額時，合併的費率為 0，不沿用主訂單的費率
    @Test
    func merged_比例費用所屬訂單沒有基準金額_費率為零() {
        // Given
        let primary = makeOrder(
            id: "P",
            chargedAmount: 0,
            feeEntries: [OrderFeeEntry.fixture(name: "海外手續費", value: Decimal(literal: "0.03666"))]
        )
        let secondary = makeOrder(id: "S", chargedAmount: 1_000)

        // When
        let merged = primary.merged(with: secondary, now: mergeDate) { _ in false }

        // Then
        #expect(merged.feeEntries.map(\.value) == [0])
    }

    // spectra-scenario: order-merge / Fee entries merge by name
    /// 驗證加權費率只捨入一次：加權值 3.6649999995% 捨入為 3.66%，先捨入到其他位數再捨入會進位成 3.67%
    @Test
    func merged_加權費率接近進位中點_只捨入一次() {
        // Given
        let primary = makeOrder(
            id: "P",
            chargedAmount: 10_000_001,
            feeEntries: [OrderFeeEntry.fixture(name: "代收手續費", value: Decimal(literal: "0.0366"))]
        )
        let secondary = makeOrder(
            id: "S",
            chargedAmount: 9_999_999,
            feeEntries: [OrderFeeEntry.fixture(name: "代收手續費", value: Decimal(literal: "0.0367"))]
        )

        // When
        let merged = primary.merged(with: secondary, now: mergeDate) { _ in false }

        // Then
        #expect(merged.feeEntries.map(\.value) == [Decimal(literal: "0.0366")])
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
            feeEntries: [OrderFeeEntry.fixture(name: "超商代收", value: Decimal(literal: "0.04"))]
        )

        // When
        let merged = primary.merged(with: secondary, now: mergeDate) { _ in false }

        // Then
        #expect(merged.feeEntries.map(\.value) == [Decimal(literal: "0.01")])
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
            value: Decimal(literal: "0.015")
        )
        let secondaryFee = OrderFeeEntry.fixture(
            name: "刷卡手續費",
            rateBase: .foreignCardPayment,
            value: Decimal(literal: "0.02")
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
        #expect(merged.feeEntries.map(\.value) == [Decimal(literal: "0.018")])
    }

    // spectra-scenario: order-merge / Fee entries merge by name
    // spectra-scenario: order-merge / Fee entries merge by name / fee entry merge
    /// 驗證主副收款金額皆為 0 時，同名比例費用沿用主訂單的 2%，不取副訂單的 3%
    @Test
    func merged_兩邊基準金額皆為零_沿用主訂單數值() {
        // Given
        let primary = makeOrder(
            id: "P",
            feeEntries: [OrderFeeEntry.fixture(name: "金流手續費", value: Decimal(literal: "0.02"))]
        )
        let secondary = makeOrder(
            id: "S",
            feeEntries: [OrderFeeEntry.fixture(name: "金流手續費", value: Decimal(literal: "0.03"))]
        )

        // When
        let merged = primary.merged(with: secondary, now: mergeDate) { _ in false }

        // Then
        #expect(merged.feeEntries.map(\.value) == [Decimal(literal: "0.02")])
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
            feeEntries: [OrderFeeEntry.fixture(name: "包材費", value: Decimal(literal: "0.02"))]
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
                    value: Decimal(literal: "0.05")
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
                    value: Decimal(literal: "0.1")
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
                    value: Decimal(literal: "0.0333")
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
                    value: Decimal(literal: "0.02")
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
    ///   - cardlessDeductionAmount: 無卡折抵金額
    ///   - cardlessSupplementAmount: 無卡補收金額
    ///   - categories: 商品類別
    ///   - campaignNames: 開團名稱
    ///   - paymentMethod: 付款方式
    ///   - reconciliationStatus: 對帳狀態
    ///   - notes: 備註
    ///   - paymentReceiptStatus: 付款收據狀態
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
        cardlessDeductionAmount: Decimal = 0,
        cardlessSupplementAmount: Decimal = 0,
        categories: [String] = ["美妝"],
        campaignNames: [String] = [],
        paymentMethod: String = "信用卡",
        reconciliationStatus: String = "",
        notes: String = "",
        paymentReceiptStatus: PaymentReceiptStatus = .pending,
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
            photos: photos,
            mergedSourceIDs: [],
            feeEntries: feeEntries
        )
    }
}
