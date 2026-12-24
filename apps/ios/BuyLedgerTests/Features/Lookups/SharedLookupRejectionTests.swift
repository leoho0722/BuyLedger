//
//  SharedLookupRejectionTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/24.
//

import Testing

@testable import BuyLedger

/// `SharedLookupRejection` 的單元測試
struct SharedLookupRejectionTests {

    /// 驗證費用項目的每一種拒絕原因都轉成共用模組的代碼，也能轉回來
    ///
    /// - Parameters:
    ///   - rejection: 費用項目被拒絕的原因
    ///   - expected: 共用模組的寫法
    @Test(arguments: [
        (FeeItemRejection.invalidValue(.emptyName), rejection("emptyName")),
        (.invalidValue(.rateOutOfRange), rejection("rateOutOfRange")),
        (.invalidValue(.negativeFixedAmount), rejection("negativeFixedAmount")),
        (.nameAlreadyUsed, rejection("nameAlreadyUsed")),
        (
            .calculationLocked(referencingOrderSources: ["官網", "門市"]),
            rejection("calculationLocked", "官網", "門市")
        ),
    ])
    func feeItemRejection_每一種原因_可以來回轉換(
        rejection: FeeItemRejection,
        expected: SharedLookupRejection
    ) {
        // When
        let converted = SharedLookupRejection(rejection)

        // Then
        #expect(converted == expected)
        #expect(expected.feeItemRejection == rejection)
    }

    /// 驗證訂單來源的每一種拒絕原因都轉成共用模組的代碼，也能轉回來
    ///
    /// - Parameters:
    ///   - rejection: 訂單來源被拒絕的原因
    ///   - expected: 共用模組的寫法
    @Test(arguments: [
        (OrderSourceRejection.emptyName, rejection("emptyName")),
        (.nameAlreadyUsed, rejection("nameAlreadyUsed")),
        (
            .invalidConfiguration(.feeItemOnSourceAndPaymentMethod(feeItemName: "稅金")),
            rejection("feeItemOnSourceAndPaymentMethod", "稅金")
        ),
        (
            .invalidConfiguration(.duplicateFeeItem(feeItemName: "稅金")),
            rejection("duplicateFeeItem", "稅金")
        ),
        (
            .invalidConfiguration(.duplicateAcceptedPaymentMethod(paymentMethodName: "轉帳")),
            rejection("duplicateAcceptedPaymentMethod", "轉帳")
        ),
        (
            .invalidConfiguration(.unknownFeeItem(feeItemName: "稅金")),
            rejection("unknownFeeItem", "稅金")
        ),
        (
            .invalidConfiguration(.unknownPaymentMethod(paymentMethodName: "轉帳")),
            rejection("unknownPaymentMethod", "轉帳")
        ),
        (
            .invalidConfiguration(.invalidValue(feeItemName: "稅金")),
            rejection("invalidValue", "稅金")
        ),
    ])
    func orderSourceRejection_每一種原因_可以來回轉換(
        rejection: OrderSourceRejection,
        expected: SharedLookupRejection
    ) {
        // When
        let converted = SharedLookupRejection(rejection)

        // Then
        #expect(converted == expected)
        #expect(expected.orderSourceRejection == rejection)
    }

    /// 驗證不認得的代碼與缺少名稱的原因都轉不出結果，不會變成其他原因
    ///
    /// - Parameter rejection: 共用模組交出的原因
    @Test(arguments: [rejection("newReason", "稅金"), rejection("duplicateFeeItem")])
    func orderSourceRejection_讀不懂的原因_沒有結果(rejection: SharedLookupRejection) {
        // Then
        #expect(rejection.feeItemRejection == nil)
        #expect(rejection.orderSourceRejection == nil)
    }
}

// MARK: - Private Method

private extension SharedLookupRejectionTests {

    /// 建立共用模組寫法的原因
    ///
    /// - Parameters:
    ///   - reason: 原因的代碼
    ///   - names: 造成違反的名稱
    /// - Returns: 被拒絕的原因
    static func rejection(_ reason: String, _ names: String...) -> SharedLookupRejection {
        SharedLookupRejection(reason: reason, names: names)
    }
}
