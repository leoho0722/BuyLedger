//
//  OrderMarginFormatStyleTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/11/25.
//

import Foundation
import Testing

@testable import BuyLedger

/// `OrderMarginFormatStyle` 的單元測試
struct OrderMarginFormatStyleTests {

    /// 驗證實付完全折抵時，零收款的毛利率顯示「—」
    ///
    /// - Throws: 收款為零的前提不成立時由 `#require` 丟出錯誤
    @Test
    func orderMargin_收款為零_顯示佔位符號() throws {
        // Given
        let order = LedgerOrder.fixture(
            status: .delivered,
            chargedAmount: 1_000,
            cardlessDeductionAmount: 1_000,
            paymentMethod: "無卡存款"
        )
        let summary = order.summary
        try #require(summary.revenue == 0)
        let locale = Locale(identifier: "en_US")

        // When
        let text = OrderMarginFormatStyle.orderMargin(locale: locale).format(summary)

        // Then
        #expect(text == "—")
    }

    /// 驗證收款 10,000、商品成本 6,000 時，兩種地區都顯示一位小數的 40.0%
    ///
    /// - Parameter localeIdentifier: 毛利率格式使用的地區識別碼
    /// - Throws: 收款為 10,000 的前提不成立時由 `#require` 丟出錯誤
    @Test(arguments: ["zh_TW", "en_US"])
    func orderMargin_正收款與各地區_顯示一位小數百分比(localeIdentifier: String) throws {
        // Given
        let order = LedgerOrder.fixture(
            status: .delivered,
            itemCost: 6_000,
            chargedAmount: 10_000,
            paymentMethod: "無卡存款"
        )
        let summary = order.summary
        try #require(summary.revenue == 10_000)
        let locale = Locale(identifier: localeIdentifier)

        // When
        let text = OrderMarginFormatStyle.orderMargin(locale: locale).format(summary)

        // Then
        #expect(text == "40.0%")
    }

    /// 驗證舊訂單折抵超過實付時，即使兩負相除得到正毛利率，收款為負仍顯示「—」
    ///
    /// - Throws: 收款為負、利潤為負或毛利率不為 1 的前提不成立時由 `#require` 丟出錯誤
    @Test
    func orderMargin_舊訂單收款為負_顯示佔位符號() throws {
        // Given
        let order = LedgerOrder.fixture(
            status: .delivered,
            chargedAmount: 1_000,
            cardlessDeductionAmount: 1_500,
            paymentMethod: "無卡存款"
        )
        let summary = order.summary
        try #require(summary.revenue == -500)
        try #require(summary.profit == -500)
        try #require(summary.margin == 1)
        let locale = Locale(identifier: "en_US")

        // When
        let text = OrderMarginFormatStyle.orderMargin(locale: locale).format(summary)

        // Then
        #expect(text == "—")
    }
}
