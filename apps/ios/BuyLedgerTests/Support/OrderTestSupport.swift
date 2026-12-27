//
//  OrderTestSupport.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/9/26.
//

import Foundation

@testable import BuyLedger

/// 提供訂單測試共用的資料
enum OrderTestSupport {

}

// MARK: - Nested Types

extension OrderTestSupport {

    /// 完整測試訂單的欄位版本
    enum FullFieldOrderVariant: Sendable {

        /// 欄位沿用舊資料
        case original

        /// 欄位已更新為新資料
        case updated
    }
}

// MARK: - Internal Method

extension OrderTestSupport {

    /// 建立固定欄位的測試訂單
    ///
    /// - Parameters:
    ///   - id: 訂單識別值
    ///   - date: 訂單日期
    ///   - photos: 訂單照片
    ///   - categories: 商品類別
    ///   - paymentMethod: 付款方式
    ///   - campaignNames: 所屬開團名稱
    /// - Returns: 套用參數後的訂單，其餘欄位為固定值
    static func makeOrder(
        id: String,
        date: Date = Date(timeIntervalSince1970: 0),
        photos: [Data] = [],
        categories: [String] = [],
        paymentMethod: String = "測試付款",
        campaignNames: [String] = []
    ) -> LedgerOrder {
        LedgerOrder.fixture(
            id: id,
            date: date,
            categories: categories,
            paymentMethod: paymentMethod,
            campaignNames: campaignNames,
            photos: photos
        )
    }

    /// 建立可區分欄位變更的完整測試訂單
    ///
    /// - Parameters:
    ///   - id: 訂單識別值
    ///   - variant: 要建立的欄位版本
    ///   - photos: 要覆寫的照片；未指定時依版本使用固定照片
    /// - Returns: 對應欄位版本的完整訂單
    static func makeFullFieldOrder(
        id: String,
        variant: FullFieldOrderVariant,
        photos: [Data]? = nil
    ) -> LedgerOrder {
        switch variant {
        case .original:
            LedgerOrder.fixture(
                id: id,
                customer: LedgerCustomer(name: "初始客戶", initials: "IN", tier: .regular),
                status: .quoting,
                currency: .usd,
                date: Date(timeIntervalSince1970: 1_700_000_000),
                items: [LedgerOrderItem(id: UUID(1), name: "商品A", quantity: 2, unitPrice: 150)],
                itemCost: 1_200,
                domesticShipping: 60,
                internationalShipping: 300,
                foreignDomesticShipping: 80,
                chargedAmount: 5_000,
                cardlessDeductionAmount: 100,
                cardlessSupplementAmount: 50,
                orderSource: "蝦皮",
                categories: ["美妝"],
                paymentMethod: "信用卡",
                notes: "初次備註",
                reconciliationStatus: "待對帳",
                campaignNames: ["春季團"],
                paymentReceiptStatus: .received,
                photos: photos ?? [Data([0x01, 0x02])],
                mergedSourceIDs: ["BL-SRC-OLD"],
                feeEntries: [
                    OrderFeeEntry.fixture(
                        name: "刷卡手續費",
                        rateBase: .foreignCardPayment,
                        value: 0.02
                    ),
                    OrderFeeEntry.fixture(
                        name: "平台手續費",
                        rounding: .roundUp,
                        value: 0.05,
                        origin: .orderSource
                    ),
                    OrderFeeEntry.fixture(name: "金流手續費", value: 0.01, origin: .paymentMethod),
                ]
            )

        case .updated:
            LedgerOrder.fixture(
                id: id,
                customer: LedgerCustomer(name: "更新後客戶", initials: "UD", tier: .vip),
                status: .delivered,
                currency: .jpy,
                date: Date(timeIntervalSince1970: 1_800_000_000),
                items: [LedgerOrderItem(id: UUID(1), name: "商品B", quantity: 5, unitPrice: 300)],
                itemCost: 2_400,
                domesticShipping: 120,
                internationalShipping: 450,
                foreignDomesticShipping: 160,
                chargedAmount: 8_000,
                cardlessDeductionAmount: 200,
                cardlessSupplementAmount: 75,
                orderSource: "露天",
                categories: ["3C"],
                paymentMethod: "orders.edit.label.bankTransfer",
                notes: "更新後備註",
                reconciliationStatus: "對帳完成",
                campaignNames: ["夏季團"],
                paymentReceiptStatus: .pending,
                photos: photos ?? [Data([0x03, 0x04, 0x05])],
                mergedSourceIDs: ["BL-SRC-NEW-1", "BL-SRC-NEW-2"],
                feeEntries: [
                    OrderFeeEntry.fixture(
                        name: "刷卡手續費",
                        rateBase: .foreignCardPayment,
                        value: 0.03
                    ),
                    OrderFeeEntry.fixture(
                        name: "平台手續費",
                        rounding: .roundUp,
                        value: 0.08,
                        origin: .orderSource
                    ),
                    OrderFeeEntry.fixture(name: "金流手續費", value: 0.02, origin: .paymentMethod),
                ]
            )
        }
    }
}
