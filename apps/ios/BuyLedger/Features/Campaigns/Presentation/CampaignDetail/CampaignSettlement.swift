//
//  CampaignSettlement.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedPresentation
import Foundation

/// 開團全部歸屬訂單的結算，不受只看未收款影響；金額單位是新台幣
struct CampaignSettlement: Equatable, Sendable {

    // MARK: - Properties

    /// 應收金額，共用模組交出的字串讀不懂時為 `nil`
    let receivables: Decimal?

    /// 已收金額，共用模組交出的字串讀不懂時為 `nil`
    let receivedAmount: Decimal?

    /// 未收金額，共用模組交出的字串讀不懂時為 `nil`
    let outstandingAmount: Decimal?

    /// 已收比例 (0 ~ 1)，用於進度條與它的百分比文字
    let receivedRatio: Double

    /// 總成本，共用模組交出的字串讀不懂時為 `nil`
    let totalCost: Decimal?

    /// 毛利，共用模組交出的字串讀不懂時為 `nil`
    let profit: Decimal?

    /// 毛利率 (0.5 是 50%)，共用模組交出的字串讀不懂時為 `nil`
    let margin: Decimal?

    /// 已到貨的訂單筆數
    let arrivedCount: Int

    /// 未取消也未合併的訂單筆數
    let expectedArrivalCount: Int

    /// 到貨比例 (0 ~ 1)，只用於進度條長度
    let arrivalRatio: Double
}

// MARK: - Init

extension CampaignSettlement {

    /// 由共用模組的結算建立
    ///
    /// - Parameters:
    ///   - settlement: 共用模組的結算
    ///   - reader: 讀取以字串交出的數值
    @MainActor
    init(
        _ settlement: SharedPresentation.campaigns.CampaignSettlement,
        reader: SharedFieldReader
    ) {
        self.init(
            receivables: reader.decimal(settlement.receivables, field: "settlement.receivables"),
            receivedAmount: reader.decimal(
                settlement.receivedAmount,
                field: "settlement.receivedAmount"
            ),
            outstandingAmount: reader.decimal(
                settlement.outstandingAmount,
                field: "settlement.outstandingAmount"
            ),
            receivedRatio: settlement.receivedRatio,
            totalCost: reader.decimal(settlement.totalCost, field: "settlement.totalCost"),
            profit: reader.decimal(settlement.profit, field: "settlement.profit"),
            margin: reader.decimal(settlement.margin, field: "settlement.margin"),
            arrivedCount: Int(settlement.arrivedCount),
            expectedArrivalCount: Int(settlement.expectedArrivalCount),
            arrivalRatio: settlement.arrivalRatio
        )
    }
}
