//
//  SharedRecordDecoderTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/24.
//

import BuyLedgerSharedData
import Foundation
import Testing

@testable import BuyLedger

/// `SharedRecordDecoder` 的單元測試；訂單的完整欄位由 `SharedOrderAdapterTests` 以真的資料庫驗證
struct SharedRecordDecoderTests {

    /// 驗證開團的每個欄位，沒有的日期維持沒有
    ///
    /// - Throws: 轉換失敗時丟出錯誤
    @Test
    func decode_開團_每個欄位都相同() throws {
        // Given
        let campaign = SharedData.RawCampaign(
            id: "C1",
            name: "春季團",
            openDateEpochMillis: 1_700_000_000_123,
            closeDateEpochMillis: 1_700_100_000_000,
            status: "closed",
            settledDateEpochMillis: nil,
            notes: "備註"
        )

        // When
        let decoded = try SharedRecordDecoder().decode(campaign)

        // Then
        #expect(
            decoded == Campaign(
                id: "C1",
                name: "春季團",
                openDate: Date(timeIntervalSince1970: 1_700_000_000.123),
                closeDate: Date(timeIntervalSince1970: 1_700_100_000),
                status: .closed,
                settledDate: nil,
                notes: "備註"
            )
        )
    }

    /// 驗證付款方式、訂單來源與費用項目的每個欄位與順序
    ///
    /// - Throws: 轉換失敗時丟出錯誤
    @Test
    func decode_主檔_每個欄位與順序都相同() throws {
        // Given
        let method = SharedData.RawPaymentMethod(name: "無卡", isCardless: true, isBankTransfer: false)
        let source = SharedData.RawOrderSource(
            name: "蝦皮",
            fees: [
                SharedData.RawFeeValue(feeItemName: "平台手續費", value: "0.05"),
                SharedData.RawFeeValue(feeItemName: "金流手續費", value: "10"),
            ],
            acceptedPaymentMethods: [
                SharedData.RawAcceptedPaymentMethod(
                    paymentMethodName: "無卡",
                    fees: [SharedData.RawFeeValue(feeItemName: "分期手續費", value: "0.025")]
                ),
            ]
        )
        let item = SharedData.RawFeeItem(
            name: "平台手續費",
            calculation: "rate",
            rateBase: "chargedAmount",
            rounding: "roundUp",
            defaultValue: "0.05",
            appliesToNewOrders: true
        )

        // When
        let decoder = SharedRecordDecoder()

        // Then
        #expect(
            decoder.decode(method)
                == PaymentMethodInfo(name: "無卡", isCardless: true, isBankTransfer: false)
        )
        #expect(
            try decoder.decode(source) == OrderSourceInfo(
                name: "蝦皮",
                fees: [
                    FeeItemValue(feeItemName: "平台手續費", value: .literal("0.05")),
                    FeeItemValue(feeItemName: "金流手續費", value: 10),
                ],
                acceptedPaymentMethods: [
                    AcceptedPaymentMethod(
                        paymentMethodName: "無卡",
                        fees: [FeeItemValue(feeItemName: "分期手續費", value: .literal("0.025"))]
                    ),
                ]
            )
        )
        #expect(
            try decoder.decode(item) == FeeItemInfo(
                name: "平台手續費",
                calculation: .rate,
                rateBase: .chargedAmount,
                rounding: .roundUp,
                defaultValue: .literal("0.05"),
                appliesToNewOrders: true
            )
        )
    }

    /// 驗證讀不懂的值以欄位名回報，代碼不含內容
    ///
    /// - Parameter unreadable: 有一個欄位讀不懂的訂單
    @Test(arguments: [
        UnreadableOrder(field: "customerTier") { .fixture(id: "A1", customerTier: "秘密") },
        UnreadableOrder(field: "status") { .fixture(id: "A1", status: "秘密") },
        UnreadableOrder(field: "chargedAmount") { .fixture(id: "A1", chargedAmount: "秘密") },
        UnreadableOrder(field: "paymentReceiptStatus") {
            .fixture(id: "A1", paymentReceiptStatus: "秘密")
        },
        UnreadableOrder(field: "items.id") {
            .fixture(
                id: "A1",
                items: [
                    SharedData.RawOrderItem(id: "秘密", name: "商品", quantity: 1, unitPrice: "1"),
                ]
            )
        },
        UnreadableOrder(field: "feeEntries.origin") {
            .fixture(
                id: "A1",
                feeEntries: [
                    SharedData.RawOrderFeeEntry(
                        name: "手續費",
                        calculation: "rate",
                        rateBase: "chargedAmount",
                        rounding: "unrounded",
                        value: "0.1",
                        origin: "秘密"
                    ),
                ]
            )
        },
    ])
    func decode_讀不懂的值_丟出欄位的代碼(unreadable: UnreadableOrder) {
        // When
        let error = #expect(throws: SharedLedgerError.self) {
            try SharedRecordDecoder().decode(unreadable.makeOrder())
        }

        // Then
        #expect(error == .failed(diagnosticCode: "unreadableValue.\(unreadable.field)"))
    }
}

// MARK: - Nested Types

extension SharedRecordDecoderTests {

    /// 有一個欄位讀不懂的訂單
    struct UnreadableOrder: CustomTestStringConvertible, Sendable {

        /// 讀不懂的欄位
        let field: String

        /// 建立訂單；共用模組的型別不是 `Sendable`，不能直接當作測試參數
        let makeOrder: @Sendable () -> SharedData.RawOrder

        /// 顯示在測試結果的說明
        var testDescription: String { field }
    }
}
