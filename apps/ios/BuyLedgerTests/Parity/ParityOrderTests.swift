//
//  ParityOrderTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/22.
//

import Foundation
import Testing

@testable import BuyLedger

/// `ParityOrder` 的單元測試，確認訂單寫進對照檔再還原後不遺漏欄位
struct ParityOrderTests {

    /// 驗證每一欄都有值的訂單經對照檔的 JSON 來回後逐欄相同，含備註、照片與費用
    ///
    /// - Throws: 寫出或讀回 JSON 失敗時拋出錯誤
    @Test
    func ledgerOrder_每一欄都有值的訂單_來回轉換後相同() throws {
        // Given
        let order = LedgerOrder(
            id: "order-1",
            customer: LedgerCustomer(name: "Amy", initials: "AM", tier: .vip),
            status: .partiallyArrived,
            currency: .jpy,
            date: Date(timeIntervalSince1970: 1_700_000_000.123),
            items: [
                LedgerOrderItem(
                    id: UUID(0),
                    name: "Tea",
                    quantity: 2,
                    unitPrice: 120
                ),
                LedgerOrderItem(
                    id: UUID(1),
                    name: "Cup",
                    quantity: 1,
                    unitPrice: 80
                ),
            ],
            itemCost: Decimal(literal: "812.5"),
            domesticShipping: 60,
            internationalShipping: 150,
            foreignDomesticShipping: Decimal(literal: "45.25"),
            chargedAmount: 1_290,
            cardlessDeductionAmount: 20,
            cardlessSupplementAmount: 10,
            orderSource: "Shop",
            categories: ["Snacks", "Tea"],
            paymentMethod: "Card",
            notes: "first\nsecond",
            reconciliationStatus: "Done",
            campaignNames: ["Spring"],
            paymentReceiptStatus: .received,
            photos: [Data([1, 2]), Data([3])],
            mergedSourceIDs: ["a", "b"],
            feeEntries: [
                OrderFeeEntry(
                    name: "Card fee",
                    calculation: .rate,
                    rateBase: .foreignCardPayment,
                    rounding: .roundDown,
                    value: Decimal(literal: "0.0367"),
                    origin: .paymentMethod
                ),
            ]
        )

        // When
        let data = try JSONEncoder().encode(ParityOrder(order))
        let restored = try JSONDecoder().decode(ParityOrder.self, from: data).ledgerOrder

        // Then
        #expect(restored == order)
    }
}
