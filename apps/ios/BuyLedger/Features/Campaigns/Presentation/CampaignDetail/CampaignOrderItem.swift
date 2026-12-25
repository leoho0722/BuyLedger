//
//  CampaignOrderItem.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedPresentation
import Foundation

/// 開團詳情分貨區的一筆訂單
struct CampaignOrderItem: Equatable, Identifiable, Sendable {

    // MARK: - Properties

    /// 訂單識別值
    let id: LedgerOrder.ID

    /// 顯示用的訂單編號短碼
    let displayID: String

    /// 商品摘要，每項商品一行；沒有商品時為 `nil`
    let itemSummary: String?

    /// 收款金額 (NT$)，共用模組交出的字串讀不懂時為 `nil`
    let chargedAmount: Decimal?

    /// 收款狀態
    let receiptStatus: PaymentReceiptStatus
}

// MARK: - Init

extension CampaignOrderItem {

    /// 由共用模組的分貨訂單建立
    ///
    /// - Parameters:
    ///   - item: 共用模組的分貨訂單
    ///   - reader: 讀取以字串交出的數值
    @MainActor
    init(_ item: SharedPresentation.campaigns.CampaignOrderItem, reader: SharedFieldReader) {
        self.init(
            id: item.orderId,
            displayID: item.displayId,
            itemSummary: item.itemSummary,
            chargedAmount: reader.decimal(
                item.chargedAmount,
                field: "distribution.orders.chargedAmount"
            ),
            receiptStatus: PaymentReceiptStatus(item.receiptStatus)
        )
    }
}

// MARK: - Computed Properties

extension CampaignOrderItem {

    /// 列上顯示的商品摘要，沒有商品時和訂單清單使用同一段文字
    var displayItemSummary: String {
        itemSummary ?? LedgerOrder.emptyItemSummary
    }
}
