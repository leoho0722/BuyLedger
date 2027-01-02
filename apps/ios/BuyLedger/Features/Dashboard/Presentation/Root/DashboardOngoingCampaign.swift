//
//  DashboardOngoingCampaign.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedPresentation
import Foundation

/// 總覽頁一個進行中的開團與它的訂單彙總
struct DashboardOngoingCampaign: Equatable, Identifiable, Sendable {

    // MARK: - Properties

    /// 開團識別值
    let id: String

    /// 開團名稱
    let name: String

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

    /// 未取消也未合併的訂單筆數
    let expectedArrivalCount: Int

    /// 到貨比例 (0 ~ 1)，只用於進度條長度
    let arrivalRatio: Double
}

// MARK: - Init

extension DashboardOngoingCampaign {

    /// 由共用模組的開團彙總建立
    ///
    /// - Parameters:
    ///   - item: 共用模組的開團彙總
    ///   - reader: 讀取以字串交出的值
    @MainActor
    init(_ item: SharedPresentation.dashboard.OngoingCampaignItem, reader: SharedFieldReader) {
        self.init(
            id: item.id,
            name: item.name,
            orderCount: Int(item.orderCount),
            receivables: reader.decimal(item.receivables, field: "ongoingCampaigns.receivables"),
            receivedAmount: reader.decimal(
                item.receivedAmount,
                field: "ongoingCampaigns.receivedAmount"
            ),
            receivedRatio: item.receivedRatio,
            arrivedCount: Int(item.arrivedCount),
            expectedArrivalCount: Int(item.expectedArrivalCount),
            arrivalRatio: item.arrivalRatio
        )
    }
}
