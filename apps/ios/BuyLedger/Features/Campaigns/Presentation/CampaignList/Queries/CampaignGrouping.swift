//
//  CampaignGrouping.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/9/29.
//

import BuyLedgerSharedPresentation
import Foundation

/// 開團列表的日期分組粒度
enum CampaignGrouping: String, CaseIterable, Sendable {

    /// 依「日」分組
    case day

    /// 依「月」分組
    case month

    /// 依「年」分組
    case year
}

// MARK: - Init

extension CampaignGrouping {

    /// 由共用模組的分組單位建立
    ///
    /// - Parameter grouping: 共用模組的分組單位
    init(_ grouping: SharedPresentation.campaigns.CampaignGrouping) {
        switch grouping {
        case .DAY:
            self = .day

        case .MONTH:
            self = .month

        case .YEAR:
            self = .year
        }
    }
}

// MARK: - Computed Properties

extension CampaignGrouping {

    /// 交給共用模組的分組單位
    var sharedCampaignGrouping: SharedPresentation.campaigns.CampaignGrouping {
        switch self {
        case .day:
            .DAY

        case .month:
            .MONTH

        case .year:
            .YEAR
        }
    }

    /// 顯示在選單中的名稱
    var title: LocalizedStringResource {
        switch self {
        case .day:
            "campaigns.general.label.groupDay"

        case .month:
            "campaigns.general.label.groupMonth"

        case .year:
            "campaigns.general.label.groupYear"
        }
    }
}

// MARK: - Identifiable

extension CampaignGrouping: Identifiable {

    /// 分組粒度的穩定識別值
    var id: String {
        rawValue
    }
}
