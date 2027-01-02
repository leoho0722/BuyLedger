//
//  CampaignDistributionItem.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedPresentation
import Foundation

/// 開團詳情分貨區的一位客戶
struct CampaignDistributionItem: Equatable, Sendable {

    // MARK: - Properties

    /// 客戶名稱
    let customerName: String

    /// 這位客戶在此開團的商品件數
    let totalQuantity: Int

    /// 這位客戶在此開團的應收金額 (NT$)，共用模組交出的字串讀不懂時為 `nil`
    let totalAmount: Decimal?

    /// 是否全部已收款
    let isFullyReceived: Bool

    /// 這位客戶在此開團的訂單，日期由新到舊
    let orders: [CampaignOrderItem]
}

// MARK: - Init

extension CampaignDistributionItem {

    /// 由共用模組的分貨列建立
    ///
    /// - Parameters:
    ///   - item: 共用模組的分貨列
    ///   - reader: 讀取以字串交出的數值
    @MainActor
    init(
        _ item: SharedPresentation.campaigns.CampaignDistributionItem,
        reader: SharedFieldReader
    ) {
        self.init(
            customerName: item.customerName,
            totalQuantity: Int(item.totalQuantity),
            totalAmount: reader.decimal(item.totalAmount, field: "distribution.totalAmount"),
            isFullyReceived: item.isFullyReceived,
            orders: item.orders.map { CampaignOrderItem($0, reader: reader) }
        )
    }
}

// MARK: - Computed Properties

extension CampaignDistributionItem {

    /// 朗讀用的收款狀態文字；全部已收款為已收款，否則為待收款
    var receiptAccessibilityLabel: LocalizedStringResource {
        isFullyReceived ? "orders.general.status.received" : "orders.filter.status.pendingPayment"
    }
}

// MARK: - Identifiable

extension CampaignDistributionItem: Identifiable {

    /// 以客戶名稱作為穩定識別值，同一開團內客戶名稱唯一
    var id: String {
        customerName
    }
}
