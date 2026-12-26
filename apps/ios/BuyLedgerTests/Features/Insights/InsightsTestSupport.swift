//
//  InsightsTestSupport.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedPresentation
import Foundation

@testable import BuyLedger

/// 分析頁測試共用的共用模組狀態與畫面統計
enum InsightsTestSupport {}

// MARK: - Internal Method

extension InsightsTestSupport {

    /// 建立共用模組的分析統計，沒有指定的部分沒有資料，總額是 0
    ///
    /// - Parameters:
    ///   - range: 統計的趨勢期間
    ///   - trend: 走勢段
    ///   - totalProfit: 期間淨獲利的字串
    ///   - profitChange: 和上期比較的比值字串
    ///   - categories: 類別排行
    ///   - costSegments: 成本區塊
    ///   - totalCost: 總成本的字串
    ///   - campaignRanks: 開團排行
    ///   - heatmap: 熱力圖
    /// - Returns: 共用模組的分析統計
    static func makeSharedAnalytics(
        range: SharedPresentation.insights.InsightsRange = .TWELVE_MONTHS,
        trend: [SharedPresentation.insights.InsightsTrendItem] = [],
        totalProfit: String = "0",
        profitChange: String? = nil,
        categories: [SharedPresentation.insights.InsightsCategoryItem] = [],
        costSegments: [SharedPresentation.insights.InsightsCostItem] = [],
        totalCost: String = "0",
        campaignRanks: [SharedPresentation.insights.InsightsCampaignRankItem] = [],
        heatmap: SharedPresentation.insights.InsightsOrderHeatmap =
            SharedPresentation.insights.InsightsOrderHeatmap(cells: [], maxCount: 1)
    ) -> SharedPresentation.insights.InsightsContent.Analytics {
        SharedPresentation.insights.InsightsContent.Analytics(
            range: range,
            trend: trend,
            totalProfit: totalProfit,
            profitChange: profitChange,
            categories: categories,
            costSegments: costSegments,
            totalCost: totalCost,
            campaignRanks: campaignRanks,
            heatmap: heatmap
        )
    }

    /// 建立畫面的分析統計，沒有指定的部分沒有資料，總額是 0
    ///
    /// - Parameters:
    ///   - trend: 走勢段
    ///   - profitChange: 和上期的比較
    ///   - costSegments: 成本區塊
    /// - Returns: 過去 12 個月的分析統計
    static func makeAnalytics(
        trend: [InsightsTrendBucket] = [],
        profitChange: InsightsAnalytics.ProfitChange = .noComparison,
        costSegments: [InsightsCostSegment] = []
    ) -> InsightsAnalytics {
        InsightsAnalytics(
            range: .twelveMonths,
            trend: trend,
            totalProfit: 0,
            profitChange: profitChange,
            categories: [],
            costSegments: costSegments,
            totalCost: 0,
            campaignRanks: [],
            heatmap: InsightsHeatmap(cells: [:], maxCount: 1)
        )
    }
}
