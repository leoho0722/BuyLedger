//
//  PaymentMethodFlagsTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/11/17.
//

import Testing

@testable import BuyLedger

/// `PaymentMethodFlags` 的單元測試，輸入與預期都以字面值列出
struct PaymentMethodFlagsTests {

    /// 驗證兩組旗標都全部關閉時，合併後的兩個旗標仍全部關閉
    @Test
    func merging_兩邊旗標全部關閉_合併後全部關閉() {
        // Given
        let leftFlags = PaymentMethodFlags(isCardless: false, isBankTransfer: false)
        let rightFlags = PaymentMethodFlags(isCardless: false, isBankTransfer: false)

        // When
        let mergedFlags = leftFlags.merging(rightFlags)

        // Then
        #expect(mergedFlags.isCardless == false)
        #expect(mergedFlags.isBankTransfer == false)
    }

    /// 驗證一邊是無卡、另一邊是銀行匯款時，合併後兩個旗標都開啟
    @Test
    func merging_一邊無卡一邊銀行匯款_合併後無卡與匯款皆開啟() {
        // Given
        let leftFlags = PaymentMethodFlags(isCardless: true, isBankTransfer: false)
        let rightFlags = PaymentMethodFlags(isCardless: false, isBankTransfer: true)

        // When
        let mergedFlags = leftFlags.merging(rightFlags)

        // Then
        #expect(mergedFlags.isCardless == true)
        #expect(mergedFlags.isBankTransfer == true)
    }
}
