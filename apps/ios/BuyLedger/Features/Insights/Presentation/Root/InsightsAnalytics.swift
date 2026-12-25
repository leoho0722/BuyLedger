//
//  InsightsAnalytics.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedPresentation
import Foundation

/// 分析頁有訂單時顯示的統計，全部以同一個期間與時間計算
struct InsightsAnalytics: Equatable, Sendable {

    // MARK: - Properties

    /// 計算這份統計的趨勢期間；切換期間後、算完之前和選擇器的期間不同
    let range: InsightsDateRange

    /// 走勢圖每段期間的標籤與淨獲利，由舊到新，30 天逐日、6 與 12 個月逐月
    let trend: [InsightsTrendBucket]

    /// 期間內淨獲利總和，共用模組交出的字串讀不懂時為 `nil`
    let totalProfit: Decimal?

    /// 淨獲利與上一個等長期間的比較
    let profitChange: ProfitChange

    /// 各類別獲利排行，由高到低
    let categories: [InsightsCategory]

    /// 成本結構各區塊，固定區塊在前、費用在後
    let costSegments: [InsightsCostSegment]

    /// 全期成本總和，共用模組交出的字串讀不懂時為 `nil`
    let totalCost: Decimal?

    /// 每團毛利排行，由高到低；沒有可排行的開團時是空清單
    let campaignRanks: [CampaignProfitRank]

    /// 過去幾週每天的下單筆數
    let heatmap: InsightsHeatmap
}

// MARK: - Init

extension InsightsAnalytics {

    /// 由共用模組的分析統計建立
    ///
    /// - Parameters:
    ///   - analytics: 共用模組的分析統計
    ///   - reader: 讀取以字串交出的數值
    @MainActor
    init(
        _ analytics: SharedPresentation.insights.InsightsContent.Analytics,
        reader: SharedFieldReader
    ) {
        // 費用的色調依它在費用中的順序輪流，固定區塊不計入順序
        var feeCount = 0
        let costSegments = analytics.costSegments.map { item in
            let segment = InsightsCostSegment(item, feeIndex: feeCount, reader: reader)
            if case .fee = segment.kind {
                feeCount += 1
            }
            return segment
        }
        self.init(
            range: InsightsDateRange(analytics.range),
            trend: analytics.trend.map { InsightsTrendBucket($0, reader: reader) },
            totalProfit: reader.decimal(analytics.totalProfit, field: "totalProfit"),
            profitChange: ProfitChange(analytics.profitChange, reader: reader),
            categories: analytics.categories.map { InsightsCategory($0, reader: reader) },
            costSegments: costSegments,
            totalCost: reader.decimal(analytics.totalCost, field: "totalCost"),
            campaignRanks: analytics.campaignRanks.map { CampaignProfitRank($0, reader: reader) },
            heatmap: InsightsHeatmap(analytics.heatmap)
        )
    }
}

// MARK: - Nested Types

extension InsightsAnalytics {

    /// 淨獲利與上一個等長期間的比較結果
    enum ProfitChange: Equatable, Sendable {

        /// 有比較值
        ///
        /// - Parameter ratio: 本期減上期後除以上期絕對值的比值
        case ratio(Decimal)

        /// 上期沒有獲利可以比較
        case noComparison

        /// 共用模組交出的比值讀不懂
        case unreadable

        /// 由共用模組的比值建立
        ///
        /// - Parameters:
        ///   - text: 正規化十進位字串，沒有比較值時為 `nil`
        ///   - reader: 讀取以字串交出的數值
        @MainActor
        init(_ text: String?, reader: SharedFieldReader) {
            guard let text else {
                self = .noComparison
                return
            }
            guard let ratio = reader.decimal(text, field: "profitChange") else {
                self = .unreadable
                return
            }
            self = .ratio(ratio)
        }
    }
}

// MARK: - Computed Properties

extension InsightsAnalytics {

    /// 相對上期的成長方向，決定成長率文字的顏色；沒有可用的比值時無法判定
    var profitTrend: BLTrend {
        guard case .ratio(let ratio) = profitChange else {
            return .unavailable
        }
        return BLTrend(delta: ratio)
    }

    #if DEBUG

    /// Preview 使用的固定統計，每張卡都有資料
    static var sample: InsightsAnalytics {
        InsightsAnalytics(
            range: .sixMonths,
            trend: [
                InsightsTrendBucket(label: "2025/11", profit: 1_200),
                InsightsTrendBucket(label: "2025/12", profit: 2_800),
                InsightsTrendBucket(label: "2026/01", profit: 1_900),
                InsightsTrendBucket(label: "2026/02", profit: 2_400),
                InsightsTrendBucket(label: "2026/03", profit: 3_100),
                InsightsTrendBucket(label: "2026/04", profit: 3_600),
            ],
            totalProfit: 15_000,
            profitChange: .ratio(Decimal(185) / 1_000),
            categories: [
                InsightsCategory(name: "美妝保養", profit: 8_600, ratio: 1),
                InsightsCategory(name: "服飾配件", profit: 5_200, ratio: 0.6),
                InsightsCategory(name: "零食", profit: 1_900, ratio: 0.22),
            ],
            costSegments: [
                InsightsCostSegment(
                    kind: .itemCost,
                    title: .catalog("orders.detail.label.itemCost"),
                    value: 12_000,
                    tone: .accent
                ),
                InsightsCostSegment(
                    kind: .domesticShipping,
                    title: .catalog("orders.detail.label.localShipping"),
                    value: 1_500,
                    tone: .teal
                ),
                InsightsCostSegment(
                    kind: .fee(name: "包材費"),
                    title: .verbatim("包材費"),
                    value: 900,
                    tone: .orange
                ),
            ],
            totalCost: 14_400,
            campaignRanks: [
                CampaignProfitRank(
                    id: "campaign-1",
                    rank: 1,
                    campaignName: "日韓美妝團",
                    profit: 12_800,
                    ratio: 1
                ),
                CampaignProfitRank(
                    id: "campaign-2",
                    rank: 2,
                    campaignName: "東京零食團",
                    profit: 7_900,
                    ratio: 0.62
                ),
            ],
            heatmap: InsightsHeatmap(
                cells: [
                    InsightsHeatmap.Key(week: 7, weekday: 0): 3,
                    InsightsHeatmap.Key(week: 7, weekday: 2): 1,
                    InsightsHeatmap.Key(week: 6, weekday: 4): 2,
                    InsightsHeatmap.Key(week: 4, weekday: 5): 5,
                ],
                maxCount: 5
            )
        )
    }

    #endif
}

// MARK: - Internal Method

extension InsightsAnalytics {

    /// 與上期比較的成長率文字
    ///
    /// - Parameter locale: App 選定、用於百分比的 `locale`
    /// - Returns: 格式化後的成長率，比值讀不懂時為「—」；沒有比較值時為 `nil`，由畫面顯示比較說明
    func profitChangeText(locale: Locale) -> String? {
        switch profitChange {
        case .ratio(let ratio):
            ratio.formatted(.trendArrowPercent(locale: locale))

        case .noComparison:
            nil

        case .unreadable:
            "—"
        }
    }

    /// 把走勢段轉成長條圖資料，獲利由 `Decimal` 轉為 `Double` 供圖表使用
    ///
    /// - Parameter locale: App 選定、用於金額描述的 `locale`
    /// - Returns: 與走勢段同順序的長條圖資料；獲利讀不懂的期間不畫長條，不當成 0
    func trendBars(locale: Locale) -> [BLBarChartValue] {
        trend.compactMap { bucket in
            bucket.profit.map {
                BLBarChartValue(
                    label: bucket.label,
                    value: NSDecimalNumber(decimal: $0).doubleValue,
                    valueDescription: $0.formatted(.twd(locale: locale))
                )
            }
        }
    }

    /// 把成本區塊轉成成本結構卡的項目，順序不變
    ///
    /// - Parameter locale: App 選定、用於金額描述的 `locale`
    /// - Returns: 每個成本區塊一個項目
    func costSlices(locale: Locale) -> [InsightsCostSlice] {
        costSegments.map {
            InsightsCostSlice($0, locale: locale)
        }
    }
}
