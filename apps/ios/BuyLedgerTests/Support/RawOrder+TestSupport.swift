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

    /// 建立測試用的原始訂單，沒有運費、折抵、費用與商品
    ///
    /// - Parameters:
    ///   - id: 訂單編號
    ///   - dateEpochMillis: 訂單日期
    ///   - chargedAmount: 收款金額
    ///   - itemCost: 商品成本
    /// - Returns: 已確認的台幣訂單
    static func fixture(
        id: String,
        dateEpochMillis: Int64 = 1_000,
        chargedAmount: String = "1000",
        itemCost: String = "600"
    ) -> SharedData.RawOrder {
        SharedData.RawOrder(
            id: id,
            customerName: "王小明",
            customerInitials: "王",
            customerTier: "new",
            status: "confirmed",
            currency: "TWD",
            dateEpochMillis: dateEpochMillis,
            items: [],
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
            paymentReceiptStatus: "pending",
            mergedSourceIds: [],
            feeEntries: []
        )
    }
}
