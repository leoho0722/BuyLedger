//
//  LegacyLedgerSnapshot+Fixture.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/24.
//

@testable import BuyLedger

// MARK: - Test Fixture

extension LegacyLedgerSnapshot {

    /// 建立測試用帳本快照，沒有指定的種類都沒有紀錄
    ///
    /// - Parameters:
    ///   - categories: 商品類別的名稱
    ///   - paymentMethods: 付款方式
    ///   - orderSources: 訂單來源
    ///   - reconciliationStatuses: 對帳狀態的名稱
    ///   - feeItems: 費用項目
    ///   - campaigns: 開團
    ///   - reminderLinks: 開團的行事曆提醒
    ///   - orders: 訂單
    /// - Returns: 測試用帳本快照
    static func fixture(
        categories: [String] = [],
        paymentMethods: [LegacyPaymentMethod] = [],
        orderSources: [LegacyOrderSource] = [],
        reconciliationStatuses: [String] = [],
        feeItems: [LegacyFeeItem] = [],
        campaigns: [LegacyCampaign] = [],
        reminderLinks: [LegacyReminderLink] = [],
        orders: [LegacyOrder] = []
    ) -> LegacyLedgerSnapshot {
        LegacyLedgerSnapshot(
            categories: categories,
            paymentMethods: paymentMethods,
            orderSources: orderSources,
            reconciliationStatuses: reconciliationStatuses,
            feeItems: feeItems,
            campaigns: campaigns,
            reminderLinks: reminderLinks,
            orders: orders
        )
    }
}
