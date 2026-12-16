//
//  PaymentMethodInfoTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/11/17.
//

import Testing

@testable import BuyLedger

/// `PaymentMethodInfo` 的單元測試，預期都以字面值列出
struct PaymentMethodInfoTests {

    /// 驗證以名稱建立無旗標的付款方式時，名稱照填，三個旗標都是關閉
    @Test
    func withoutFlags_指定名稱_三個旗標皆為關閉() {
        // Given
        let name = "信用卡"

        // When
        let info = PaymentMethodInfo.withoutFlags(name: name)

        // Then
        #expect(info.name == "信用卡")
        #expect(info.isCardless == false)
        #expect(info.isBankTransfer == false)
        #expect(info.isCashOnDelivery == false)
    }
}
