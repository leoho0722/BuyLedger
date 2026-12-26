//
//  CampaignListFigures.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedPresentation
import Foundation

/// 開團清單列顯示的訂單彙總
struct CampaignListFigures: Equatable, Sendable {

    // MARK: - Properties

    /// 訂單筆數
    let orderCount: Int

    /// 應收金額 (NT$)，共用模組交出的字串讀不懂時為 `nil`
    let receivables: Decimal?

    /// 已收金額 (NT$)，共用模組交出的字串讀不懂時為 `nil`
    let receivedAmount: Decimal?

    /// 已收比例 (0 ~ 1)，只用於進度條長度
    let receivedRatio: Double

    /// 已到貨的訂單筆數
    let arrivedCount: Int

    /// 等待到貨與已到貨的訂單筆數
    let activeCount: Int

    /// 到貨比例 (0 ~ 1)，只用於進度條長度
    let deliveryRatio: Double
}

// MARK: - Init

extension CampaignListFigures {

    /// 由共用模組的清單列彙總建立
    ///
    /// - Parameters:
    ///   - figures: 共用模組的清單列彙總
    ///   - reader: 讀取以字串交出的數值
    @MainActor
    init(_ figures: SharedPresentation.campaigns.CampaignListFigures, reader: SharedFieldReader) {
        self.init(
            orderCount: Int(figures.orderCount),
            receivables: reader.decimal(figures.receivables, field: "campaigns.receivables"),
            receivedAmount: reader.decimal(
                figures.receivedAmount,
                field: "campaigns.receivedAmount"
            ),
            receivedRatio: figures.receivedRatio,
            arrivedCount: Int(figures.arrivedCount),
            activeCount: Int(figures.activeCount),
            deliveryRatio: figures.deliveryRatio
        )
    }
}
