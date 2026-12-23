//
//  InsightsStats.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/7/12.
//

import Foundation

/// 分析頁的整體統計，依訂單、趨勢期間與基準時間計算
struct InsightsStats: Equatable {

    // MARK: - Properties

    /// 走勢圖每段期間的標籤與淨獲利，30 天逐日、6 與 12 個月逐月
    let trendBuckets: [InsightsTrendBucket]

    /// 期間內淨獲利總和
    let totalProfit: Decimal

    /// 本期相對上期的比值，即本期減上期後除以上期絕對值，捨入到小數十位；`nil` 表示沒有比較值
    let trendRatio: Decimal?

    /// 各分類獲利排行 (由高到低，獲利相同時依名稱)
    let categories: [InsightsCategory]

    /// 成本結構各區塊，固定區塊在前、依名稱排序的費用在後；金額為零的區塊不列入
    let costSegments: [InsightsCostSegment]

    /// 全期成本總和
    let totalCost: Decimal

    // MARK: - Init

    /// 依訂單清單、趨勢期間與基準時間計算分析頁統計
    ///
    /// - Parameters:
    ///   - orders: 目前訂單清單
    ///   - range: 趨勢期間
    ///   - referenceDate: 基準「現在」時間，決定走勢區間與上期對照範圍
    ///   - calendar: 用來分組走勢與計算期間的曆法
    init(
        orders: [LedgerOrder],
        range: InsightsDateRange,
        referenceDate: Date,
        calendar: Calendar
    ) {
        let attributedOrders = LedgerOrder.revenueAttributionOrders(from: orders)
        let trendBuckets = Self.makeTrendBuckets(
            attributedOrders: attributedOrders,
            range: range,
            calendar: calendar,
            now: referenceDate
        )
        let totalProfit = trendBuckets.map(\.profit).reduce(Decimal.zero, +)
        let priorPeriodProfit = Self.previousPeriodProfit(
            attributedOrders: attributedOrders,
            range: range,
            calendar: calendar,
            now: referenceDate
        )
        let trendRatio: Decimal?
        if let priorPeriodProfit, priorPeriodProfit != 0 {
            trendRatio = ((totalProfit - priorPeriodProfit) / abs(priorPeriodProfit))
                .roundedToTenDecimalPlaces()
        } else {
            trendRatio = nil
        }

        self.trendBuckets = trendBuckets
        self.totalProfit = totalProfit
        self.trendRatio = trendRatio
        self.categories = Self.categoryBreakdown(orders: orders)
        let summaries = attributedOrders.map(\.summary)
        self.costSegments = Self.makeCostSegments(summaries: summaries)
        self.totalCost = summaries.map(\.totalCost).reduce(Decimal.zero, +)
    }
}

// MARK: - Internal Method

extension InsightsStats {

    /// 計算各開團毛利排行與相對比例
    ///
    /// - Parameters:
    ///   - campaigns: 目前所有開團
    ///   - orders: 目前所有訂單；用於以 ``CampaignSummary`` 彙總各團毛利
    /// - Returns: 已排序並附上名次與比例的排行資料，毛利相同時依名稱、再依編號；無可排行開團時為空陣列
    static func campaignProfitRanking(
        campaigns: [Campaign],
        orders: [LedgerOrder]
    ) -> [CampaignProfitRank] {
        // 一次掃描全部訂單即可彙總各團，不必每團各掃一遍
        let summaries = CampaignSummary.batch(campaignNames: campaigns.map(\.name), orders: orders)
        let ranked = campaigns
            .map { campaign in
                let summary = summaries[campaign.name]
                    ?? CampaignSummary(campaignName: campaign.name, orders: [])
                return (campaign: campaign, summary: summary)
            }
            .filter { $0.summary.orderCount > 0 }
            .sorted { lhs, rhs in
                guard lhs.summary.profit == rhs.summary.profit else {
                    return lhs.summary.profit > rhs.summary.profit
                }
                // `String` 的 `==` 把不同的 Unicode 形式視為同名，所以用排序規則判斷是否真的同名
                let lhsName = lhs.campaign.name
                let rhsName = rhs.campaign.name
                if LookupNameOrdering.areInIncreasingOrder(lhsName, rhsName) {
                    return true
                }
                if LookupNameOrdering.areInIncreasingOrder(rhsName, lhsName) {
                    return false
                }
                return LedgerReadOrder.isIdentifier(lhs.campaign.id, orderedBefore: rhs.campaign.id)
            }
        let topProfit = NSDecimalNumber(decimal: ranked.first?.summary.profit ?? 0).doubleValue
        return ranked.enumerated().map { index, item in
            CampaignProfitRank(
                id: item.campaign.id,
                rank: index + 1,
                campaignName: item.campaign.name,
                profit: item.summary.profit,
                ratio: Self.profitRatio(profit: item.summary.profit, topProfit: topProfit)
            )
        }
    }
}

// MARK: - Private Method

private extension InsightsStats {

    /// 依 `range` 產生走勢圖資料：30 天逐日、6 與 12 個月逐月，由舊到新排列
    ///
    /// - Parameters:
    ///   - attributedOrders: 依營收歸屬口徑計入的訂單
    ///   - range: 趨勢期間
    ///   - calendar: 用來分組與格式化標籤的曆法，包含時區
    ///   - now: 基準日
    /// - Returns: 各段期間的標籤與淨獲利
    static func makeTrendBuckets(
        attributedOrders: [LedgerOrder],
        range: InsightsDateRange,
        calendar: Calendar,
        now: Date
    ) -> [InsightsTrendBucket] {
        switch range {
        case .thirtyDays:
            return Self.dailyTrendBuckets(
                attributedOrders: attributedOrders,
                calendar: calendar,
                now: now
            )

        case .sixMonths:
            return Self.monthlyTrendBuckets(
                attributedOrders: attributedOrders,
                monthCount: 6,
                labelFormat: "\(year: .padded(4))/\(month: .twoDigits)",
                calendar: calendar,
                now: now
            )

        case .twelveMonths:
            return Self.monthlyTrendBuckets(
                attributedOrders: attributedOrders,
                monthCount: 12,
                labelFormat: "\(year: .twoDigits)/\(month: .twoDigits)",
                calendar: calendar,
                now: now
            )
        }
    }

    /// 產生過去 30 天逐日的走勢段，標籤格式為 `MM/dd`
    ///
    /// - Parameters:
    ///   - attributedOrders: 依營收歸屬口徑計入的訂單
    ///   - calendar: 用來分組與格式化標籤的曆法，包含時區
    ///   - now: 基準日
    /// - Returns: 30 段逐日的標籤與淨獲利，由舊到新排列
    static func dailyTrendBuckets(
        attributedOrders: [LedgerOrder],
        calendar: Calendar,
        now: Date
    ) -> [InsightsTrendBucket] {
        var buckets: [InsightsTrendBucket] = []
        for offset in (0..<30).reversed() {
            if let dayStart = calendar.date(byAdding: .day, value: -offset, to: now),
               let interval = calendar.dateInterval(of: .day, for: dayStart) {
                let dayProfit = attributedOrders
                    .filter { (interval.start..<interval.end).contains($0.date) }
                    .map(\.summary.profit)
                    .reduce(Decimal.zero, +)

                // 30 天逐日標籤格式：MM/dd (verbatim，不受 locale 影響)
                let label = dayStart.formatted(
                    .verbatim(
                        "\(month: .twoDigits)/\(day: .twoDigits)",
                        timeZone: calendar.timeZone,
                        calendar: calendar
                    )
                )
                buckets.append(InsightsTrendBucket(label: label, profit: dayProfit))
            }
        }
        return buckets
    }

    /// 產生過去若干個月逐月的走勢段，由舊到新排列
    ///
    /// - Parameters:
    ///   - attributedOrders: 依營收歸屬口徑計入的訂單
    ///   - monthCount: 要產生的月數
    ///   - labelFormat: 每段的標籤格式，為 verbatim 格式字串
    ///   - calendar: 用來分組與格式化標籤的曆法，包含時區
    ///   - now: 基準日
    /// - Returns: 每個月的標籤與淨獲利，由舊到新排列
    static func monthlyTrendBuckets(
        attributedOrders: [LedgerOrder],
        monthCount: Int,
        labelFormat: Date.FormatString,
        calendar: Calendar,
        now: Date
    ) -> [InsightsTrendBucket] {
        var buckets: [InsightsTrendBucket] = []
        for offset in (0..<monthCount).reversed() {
            if let monthStart = calendar.date(byAdding: .month, value: -offset, to: now),
               let interval = calendar.dateInterval(of: .month, for: monthStart) {
                let monthProfit = attributedOrders
                    .filter { (interval.start..<interval.end).contains($0.date) }
                    .map(\.summary.profit)
                    .reduce(Decimal.zero, +)

                let label = monthStart.formatted(
                    .verbatim(labelFormat, timeZone: calendar.timeZone, calendar: calendar)
                )
                buckets.append(InsightsTrendBucket(label: label, profit: monthProfit))
            }
        }
        return buckets
    }

    /// 計算上一個等長期間的淨獲利
    ///
    /// - Parameters:
    ///   - attributedOrders: 依營收歸屬口徑計入的訂單
    ///   - range: 趨勢期間
    ///   - calendar: 用來算日期的曆法
    ///   - now: 目前期間的結束基準
    /// - Returns: 對等期間的累計獲利；無對等資料或合計為零時為 `nil`
    static func previousPeriodProfit(
        attributedOrders: [LedgerOrder],
        range: InsightsDateRange,
        calendar: Calendar,
        now: Date
    ) -> Decimal? {
        let unit: Calendar.Component
        let length: Int

        switch range {
        case .thirtyDays:
            unit = .day
            length = 30

        case .sixMonths:
            unit = .month
            length = 6

        case .twelveMonths:
            unit = .month
            length = 12
        }

        let offset = -length
        guard let priorEnd = calendar.date(byAdding: unit, value: offset, to: now),
              let priorStart = calendar.date(byAdding: unit, value: offset, to: priorEnd) else {
            return nil
        }

        let total = attributedOrders
            .filter { (priorStart..<priorEnd).contains($0.date) }
            .map(\.summary.profit)
            .reduce(Decimal.zero, +)

        // 前一同期沒有訂單或獲利合計為零時，都視為無從比較
        guard total != 0 else {
            return nil
        }
        return total
    }

    /// 依合併前收益 (不計合併後產生的新訂單) 計算各類別獲利與相對第一名的比例
    ///
    /// - Parameter orders: 全部訂單
    /// - Returns: 各類別獲利排行，獲利相同時依名稱排列；比例以第一名獲利為分母並夾在 0 到 1 之間
    static func categoryBreakdown(orders: [LedgerOrder]) -> [InsightsCategory] {
        var profitByName: [String: Decimal] = [:]
        for order in orders.filter(\.isCountedInCategoryBreakdown) {
            let profit = order.summary.profit
            for category in order.categories {
                let name = category.trimmingCharacters(in: .whitespacesAndNewlines)
                if !name.isEmpty {
                    profitByName[name, default: 0] += profit
                }
            }
        }

        let ranked = profitByName
            .map { (name: $0.key, profit: $0.value) }
            .sorted { lhs, rhs in
                guard lhs.profit == rhs.profit else {
                    return lhs.profit > rhs.profit
                }
                return LookupNameOrdering.areInIncreasingOrder(lhs.name, rhs.name)
            }
        let topProfit = NSDecimalNumber(decimal: ranked.first?.profit ?? 0).doubleValue
        return ranked.map {
            InsightsCategory(
                name: $0.name,
                profit: $0.profit,
                ratio: Self.profitRatio(profit: $0.profit, topProfit: topProfit)
            )
        }
    }

    /// 把類別或開團的獲利換算為相對第一名獲利的比例
    ///
    /// - Parameters:
    ///   - profit: 該項目的獲利
    ///   - topProfit: 第一名的獲利；非正數時無法作為分母
    /// - Returns: 0 到 1 之間的比例，分母不為正時為 0
    static func profitRatio(profit: Decimal, topProfit: Double) -> Double {
        guard topProfit > 0 else {
            return 0
        }
        let ratio = NSDecimalNumber(decimal: profit).doubleValue / topProfit
        return min(max(ratio, 0), 1)
    }

    /// 組出成本結構的區塊：固定區塊依商品成本、國內運費、國際運費、來源國當地運費排列，其後接依名稱排序的費用
    ///
    /// - Parameter summaries: 依營收歸屬口徑計入的訂單的財務摘要
    /// - Returns: 金額為零的區塊不列入，各區塊金額相加等於這些訂單的總成本
    static func makeCostSegments(summaries: [OrderSummary]) -> [InsightsCostSegment] {
        let fixedSegments = [
            InsightsCostSegment(
                kind: .itemCost,
                title: .catalog("orders.detail.label.itemCost"),
                value: summaries.map(\.itemCost).reduce(Decimal.zero, +),
                tone: .accent
            ),
            InsightsCostSegment(
                kind: .domesticShipping,
                title: .catalog("orders.detail.label.localShipping"),
                value: summaries.map(\.domesticShipping).reduce(Decimal.zero, +),
                tone: .teal
            ),
            InsightsCostSegment(
                kind: .internationalShipping,
                title: .catalog("orders.detail.label.internationalShipping"),
                value: summaries.map(\.internationalShipping).reduce(Decimal.zero, +),
                tone: .purple
            ),
            InsightsCostSegment(
                kind: .foreignDomesticShipping,
                title: .catalog("orders.detail.label.foreignLocalShipping"),
                value: summaries.map(\.foreignDomesticShipping).reduce(Decimal.zero, +),
                tone: .indigo
            ),
        ]
        return fixedSegments.filter { $0.value > 0 }
            + Self.feeCostSegments(summaries: summaries)
    }

    /// 依費用名稱跨訂單加總，金額為零的費用不列入，依名稱排序後輪流使用費用色調
    ///
    /// - Parameter summaries: 依營收歸屬口徑計入的訂單的財務摘要
    /// - Returns: 每個費用名稱一個區塊，順序與費用名稱排序一致
    static func feeCostSegments(summaries: [OrderSummary]) -> [InsightsCostSegment] {
        var totalByName: [String: Decimal] = [:]
        for line in summaries.flatMap(\.feeLines) {
            totalByName[line.name, default: 0] += line.amount
        }
        let namedTotals = totalByName
            .map { (name: $0.key, value: $0.value) }
            .filter { $0.value > 0 }
            .sorted { lhs, rhs in LookupNameOrdering.areInIncreasingOrder(lhs.name, rhs.name) }
        return namedTotals.enumerated().map { index, total in
            InsightsCostSegment(
                kind: .fee(name: total.name),
                title: .verbatim(total.name),
                value: total.value,
                tone: InsightsCostSegment.Tone.feeTone(at: index)
            )
        }
    }
}
