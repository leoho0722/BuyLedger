//
//  CampaignSubgroup.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/9/29.
//

import BuyLedgerSharedPresentation
import Foundation

/// 頂層日期區段下的次級分組
struct CampaignSubgroup: Equatable, Identifiable, Sendable {

    // MARK: - Properties

    /// 子群組識別值，使用該子群組的起始時刻；沒有子標題時使用所屬區段的起始時刻
    let id: Date

    /// 尚未格式化的子標題內容；最細粒度時為 `nil`
    let title: CampaignSectionTitle?

    /// 該子群組內的開團，依開團日期由新到舊排序 (同一時刻再依名稱)
    let campaigns: [CampaignListItem]
}

// MARK: - Init

extension CampaignSubgroup {

    /// 由共用模組的子群組建立
    ///
    /// - Parameters:
    ///   - subgroup: 共用模組的子群組
    ///   - sectionStart: 所屬區段的起始時刻
    ///   - reader: 讀取以字串交出的數值
    @MainActor
    init(
        _ subgroup: SharedPresentation.campaigns.CampaignSubgroup,
        sectionStart: Date,
        reader: SharedFieldReader
    ) {
        self.init(
            id: subgroup.title.map { EpochMilliseconds($0.dateEpochMillis).date } ?? sectionStart,
            title: subgroup.title.map { CampaignSectionTitle($0) },
            campaigns: subgroup.campaigns.map { CampaignListItem($0, reader: reader) }
        )
    }
}
