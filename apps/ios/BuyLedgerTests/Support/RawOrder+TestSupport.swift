//
//  RawOrder+TestSupport.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/24.
//

import BuyLedgerSharedData

@testable import BuyLedger

// MARK: - Internal Method

extension SharedData.RawOrder {

    /// 建立測試用的原始訂單，沒有運費與折抵，預設沒有費用與商品
    ///
    /// - Parameters:
    ///   - id: 訂單編號
    ///   - dateEpochMillis: 訂單日期
    ///   - customerTier: 客戶分級
    ///   - status: 訂單狀態
    ///   - items: 商品
    ///   - itemCost: 商品成本
    ///   - chargedAmount: 收款金額
    ///   - paymentReceiptStatus: 收款狀態
    ///   - feeEntries: 費用
    /// - Returns: 已確認的台幣訂單
    static func fixture(
        id: String,
        dateEpochMillis: Int64 = 1_000,
        customerTier: String = "new",
        status: String = "confirmed",
        items: [SharedData.RawOrderItem] = [],
        itemCost: String = "600",
        chargedAmount: String = "1000",
        paymentReceiptStatus: String = "pending",
        feeEntries: [SharedData.RawOrderFeeEntry] = []
    ) -> SharedData.RawOrder {
        SharedData.RawOrder(
            id: id,
            customerName: "王小明",
            customerInitials: "王",
            customerTier: customerTier,
            status: status,
            currency: "TWD",
            dateEpochMillis: dateEpochMillis,
            items: items,
            itemCost: itemCost,
            domesticShipping: "0",
            internationalShipping: "0",
            foreignDomesticShipping: "0",
            chargedAmount: chargedAmount,
            cardlessDeductionAmount: "0",
            cardlessSupplementAmount: "0",
            orderSource: "",
            categories: [],
            paymentMethod: "",
            notes: "",
            reconciliationStatus: "",
            campaignNames: [],
            paymentReceiptStatus: paymentReceiptStatus,
            mergedSourceIds: [],
            feeEntries: feeEntries
        )
    }
}
