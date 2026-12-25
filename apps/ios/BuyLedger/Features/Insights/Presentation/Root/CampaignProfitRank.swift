//
//  CampaignProfitRank.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/10/16.
//

import BuyLedgerSharedPresentation
import Foundation

/// 每團毛利排行的單列資料
struct CampaignProfitRank: Identifiable, Equatable, Sendable {

    // MARK: - Properties

    /// 對應開團的識別值
    let id: Campaign.ID

    /// 名次 (由 1 起算，依毛利由高到低，毛利相同時依名稱、再依編號)
    let rank: Int

    /// 開團名稱
    let campaignName: String

    /// 該團毛利，共用模組交出的字串讀不懂時為 `nil`
    let profit: Decimal?

    /// 相對於最高毛利團的比例 (0...1)，供進度條呈現
    let ratio: Double
}

// MARK: - Init

extension CampaignProfitRank {

    /// 由共用模組的開團排行列建立
    ///
    /// - Parameters:
    ///   - item: 共用模組的開團排行列
    ///   - reader: 讀取以字串交出的數值
    @MainActor
    init(_ item: SharedPresentation.insights.InsightsCampaignRankItem, reader: SharedFieldReader) {
        self.init(
            id: item.id,
            rank: Int(item.rank),
            campaignName: item.campaignName,
            profit: reader.decimal(item.profit, field: "campaignRanks.profit"),
            ratio: item.ratio
        )
    }
}
