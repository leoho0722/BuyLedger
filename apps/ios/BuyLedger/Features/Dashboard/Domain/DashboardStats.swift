//
//  DashboardStats.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/7/12.
//

import Foundation

/// 總覽頁使用的本月與走勢統計
struct DashboardStats: Equatable {

    // MARK: - Properties

    /// 本月依營收歸屬口徑計入的營業額
    let revenue: Decimal

    /// 本月成本
    let cost: Decimal

    /// 本月淨獲利
    let profit: Decimal

    /// 毛利率 (`profit` / `revenue`)，捨入到小數十位
    let margin: Decimal

    /// 進行中 (`confirmed` / `purchased` / `shipping` / `partiallyArrived` / `arrived`) 的訂單數
    let activeCount: Int

    /// 本月依營收歸屬口徑計入的訂單筆數
    let orderCount: Int

    /// 月目標金額；0 表示未設定
    let goal: Decimal

    /// 已達月目標的比例 (0 ~ 1)，只用於進度條長度
    let goalProgress: CGFloat

    /// 已達月目標的整數百分比 (0 ~ 100)，小數直接捨去；未設定目標時為 0
    let goalPercent: Int

    /// 近 12 個月的淨獲利走勢值
    let sparkline: [Double]

    /// 近期訂單 (依日期由新到舊取前 4 筆，日期相同時依編號)
    let recentOrders: [LedgerOrder]

    /// 相對上月的營業額成長率；無法比較時為 `nil`
    let revenueDelta: Decimal?

    /// 成本相對上月的成長率 (小數形式)；上月為 0 或無資料時為 `nil`
    let costDelta: Decimal?

    /// 淨獲利相對上月的成長率 (小數形式)；上月為 0 或無資料時為 `nil`
    let profitDelta: Decimal?

    /// 毛利率相對上月的差 (百分點，0.024 即 +2.4pt)；上月無資料時為 `nil`
    let marginDelta: Decimal?

    // MARK: - Init

    /// 依訂單清單、月度目標與基準時間計算總覽頁統計
    ///
    /// - Parameters:
    ///   - orders: 目前的訂單清單
    ///   - monthlyGoal: 月度淨獲利目標 (來自 `SettingsFeature`；`0` 代表未設定)
    ///   - referenceDate: 決定月份與走勢圖範圍的基準時間
    ///   - calendar: 用來算月份區間的曆法
    init(
        orders: [LedgerOrder],
        monthlyGoal: Decimal,
        referenceDate: Date,
        calendar: Calendar
    ) {
        let attributedOrders = LedgerOrder.revenueAttributionOrders(from: orders)
        let current = DashboardStats.monthlyTotals(
            orders: attributedOrders,
            calendar: calendar,
            referenceDate: referenceDate
        )
        let previous: MonthlyTotals = {
            guard let priorMonth = calendar.date(
                byAdding: .month,
                value: -1,
                to: referenceDate
            ) else {
                return .empty
            }
            return DashboardStats.monthlyTotals(
                orders: attributedOrders,
                calendar: calendar,
                referenceDate: priorMonth
            )
        }()

        let activeCount = orders.count {
            OrderStatus.activeStatuses.contains($0.status)
        }

        let pct: CGFloat
        if monthlyGoal == 0 {
            pct = 0
        } else {
            let raw = NSDecimalNumber(decimal: current.profit / monthlyGoal).doubleValue
            pct = CGFloat(min(1.0, max(0.0, raw)))
        }

        let recent = orders
            .sorted(by: LedgerReadOrder.areInIncreasingOrder)
            .prefix(4)

        self.revenue = current.revenue
        self.cost = current.cost
        self.profit = current.profit
        self.margin = current.margin
        self.activeCount = activeCount
        self.orderCount = current.orderCount
        self.goal = monthlyGoal
        self.goalProgress = pct
        self.goalPercent = DashboardStats.goalPercent(profit: current.profit, goal: monthlyGoal)
        self.sparkline = DashboardStats.monthlyProfitSparkline(
            orders: attributedOrders,
            calendar: calendar,
            referenceDate: referenceDate
        )
        self.recentOrders = Array(recent)
        self.revenueDelta = DashboardStats.ratio(
            current: current.revenue,
            previous: previous.revenue
        )
        self.costDelta = DashboardStats.ratio(current: current.cost, previous: previous.cost)
        self.profitDelta = DashboardStats.ratio(current: current.profit, previous: previous.profit)
        self.marginDelta = previous.orderCount == 0 ? nil : current.margin - previous.margin
    }
}

// MARK: - Nested Types

private extension DashboardStats {

    /// 任意月份的彙總值，用來複用「本月」與「上月」的計算
    struct MonthlyTotals {

        /// 整月無資料時使用的零值彙總，避免呼叫端各自處理 `nil`
        static let empty = MonthlyTotals(
            revenue: 0,
            cost: 0,
            profit: 0,
            margin: 0,
            orderCount: 0
        )

        /// 該月依營收歸屬口徑計入的訂單營業額總和
        let revenue: Decimal

        /// 該月依營收歸屬口徑計入的訂單成本總和 (含商品、運費與手續費)
        let cost: Decimal

        /// 該月依營收歸屬口徑計入的訂單淨獲利總和 (`revenue - cost`)
        let profit: Decimal

        /// 該月的訂單毛利率；營收為 0 時為 0
        let margin: Decimal

        /// 該月的訂單筆數，用於判斷是否有資料可比較
        let orderCount: Int
    }
}

// MARK: - Private Method

private extension DashboardStats {

    /// 彙總指定基準日期所在月份的訂單營業額、成本、獲利與筆數
    ///
    /// - Parameters:
    ///   - orders: 已依營收歸屬口徑篩出的訂單清單
    ///   - calendar: 用來算月份區間的曆法
    ///   - referenceDate: 基準日期，會以此日的所在月份為查詢範圍
    /// - Returns: 月度彙總值；找不到月份區間時回傳 `.empty`
    static func monthlyTotals(
        orders: [LedgerOrder],
        calendar: Calendar,
        referenceDate: Date
    ) -> MonthlyTotals {
        guard let interval = calendar.dateInterval(of: .month, for: referenceDate) else {
            return .empty
        }

        let monthOrders = orders.filter { (interval.start..<interval.end).contains($0.date) }

        var revenue: Decimal = 0
        var cost: Decimal = 0
        var profit: Decimal = 0
        for order in monthOrders {
            let summary = order.summary
            revenue += summary.revenue
            cost += summary.totalCost
            profit += summary.profit
        }
        let margin: Decimal = revenue == 0 ? 0 : (profit / revenue).roundedToTenDecimalPlaces()

        return MonthlyTotals(
            revenue: revenue,
            cost: cost,
            profit: profit,
            margin: margin,
            orderCount: monthOrders.count
        )
    }

    /// 產生最近 12 個月的淨獲利走勢資料
    ///
    /// - Parameters:
    ///   - orders: 已依營收歸屬口徑篩出的訂單清單
    ///   - calendar: 用來計算月份的曆法
    ///   - referenceDate: 基準日期 (即「最後一個月」的所在日期)
    /// - Returns: 共 12 個 `Double` 的走勢值
    static func monthlyProfitSparkline(
        orders: [LedgerOrder],
        calendar: Calendar,
        referenceDate: Date
    ) -> [Double] {
        return (0..<12).reversed().map { offset in
            let start = calendar.date(byAdding: .month, value: -offset, to: referenceDate)
            guard let start,
                  let interval = calendar.dateInterval(of: .month, for: start) else {
                return 0
            }

            let total = orders
                .filter {
                    (interval.start..<interval.end).contains($0.date)
                }
                .reduce(Decimal.zero) { partial, order in
                    partial + order.summary.profit
                }

            return NSDecimalNumber(decimal: total).doubleValue
        }
    }

    /// 計算月目標的整數百分比，以十進位計算，避免浮點誤差讓剛好是整數的百分比少 1
    ///
    /// - Parameters:
    ///   - profit: 本月獲利
    ///   - goal: 月目標金額；0 表示未設定
    /// - Returns: 捨去小數後夾在 0 至 100 的百分比；未設定目標時為 0
    static func goalPercent(profit: Decimal, goal: Decimal) -> Int {
        guard goal != 0 else {
            return 0
        }
        // 先乘再除：比例剛好是整數百分比時除得盡，不會被截斷
        let percent = (profit * 100 / goal).roundedDownToInteger()
        return NSDecimalNumber(decimal: min(100, max(0, percent))).intValue
    }

    /// 計算成長率並捨入到小數十位；上期為負數時以絕對值為分母
    ///
    /// - Parameters:
    ///   - current: 本期值
    ///   - previous: 上期值
    /// - Returns: 成長率 (小數)，上期為 0 時 `nil`
    static func ratio(current: Decimal, previous: Decimal) -> Decimal? {
        guard previous != 0 else {
            return nil
        }
        return ((current - previous) / abs(previous)).roundedToTenDecimalPlaces()
    }
}
