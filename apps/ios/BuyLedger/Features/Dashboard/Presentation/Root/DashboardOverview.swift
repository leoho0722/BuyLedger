//
//  DashboardOverview.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedPresentation
import Foundation

/// 總覽頁有訂單時顯示的統計，全部以同一個時間與時區計算
struct DashboardOverview: Equatable, Sendable {

    // MARK: - Properties

    /// 計算當時的時間，它所在的月份是本月
    let calculatedAt: Date

    /// 計算採用的時區，系統不認得共用模組交出的識別碼時為 `nil`
    let timeZone: TimeZone?

    /// 本月的金額與筆數
    let month: DashboardMonth

    /// 進行中的訂單筆數，不限本月
    let activeOrderCount: Int

    /// 月目標與進度，沒有設定目標時為 `nil`
    let goal: DashboardGoal?

    /// 近 12 個月的淨獲利，由舊到新，只用於走勢圖
    let profitTrend: [Double]

    /// 進行中的開團，依開團清單的順序；沒有時是空清單
    let ongoingCampaigns: [DashboardOngoingCampaign]

    /// 最近的訂單，由新到舊
    let recentOrders: [DashboardRecentOrder]
}

// MARK: - Init

extension DashboardOverview {

    /// 由共用模組的總覽統計建立
    ///
    /// - Parameters:
    ///   - overview: 共用模組的總覽統計
    ///   - reader: 讀取以字串交出的值
    @MainActor
    init(
        _ overview: SharedPresentation.dashboard.DashboardContent.Overview,
        reader: SharedFieldReader
    ) {
        self.init(
            calculatedAt: EpochMilliseconds(overview.calculatedAtEpochMillis).date,
            timeZone: reader.timeZone(overview.timeZoneId, field: "timeZoneId"),
            month: DashboardMonth(overview.month, reader: reader),
            activeOrderCount: Int(overview.activeOrderCount),
            goal: overview.goal.map { DashboardGoal($0, reader: reader) },
            profitTrend: overview.profitTrend,
            ongoingCampaigns: overview.ongoingCampaigns.map {
                DashboardOngoingCampaign($0, reader: reader)
            },
            recentOrders: overview.recentOrders.map { DashboardRecentOrder($0, reader: reader) }
        )
    }
}

// MARK: - Computed Properties

#if DEBUG

extension DashboardOverview {

    /// Preview 使用的固定統計，包含一個進行中的開團與兩筆近期訂單
    static var sample: DashboardOverview {
        DashboardOverview(
            calculatedAt: Date(timeIntervalSince1970: 1_777_507_200),
            timeZone: TimeZone(secondsFromGMT: 0),
            month: DashboardMonth(
                revenue: 53_780,
                cost: 44_896,
                profit: 8_884,
                margin: Decimal(165) / 1_000,
                orderCount: 7,
                revenueChange: Decimal(182) / 1_000,
                costChange: Decimal(-34) / 1_000,
                profitChange: Decimal(256) / 1_000,
                marginChange: Decimal(24) / 1_000
            ),
            activeOrderCount: 4,
            goal: DashboardGoal(amount: 80_000, progress: 0.11, percent: 11),
            profitTrend: [
                3_200, 4_100, 3_800, 5_200, 4_900, 6_100, 5_700, 6_800, 7_200, 6_900, 7_074, 8_884,
            ],
            ongoingCampaigns: [
                DashboardOngoingCampaign(
                    id: "CMP-SAMPLE-KR-APR",
                    name: "四月韓國團",
                    orderCount: 3,
                    receivables: 16_780,
                    receivedAmount: 11_800,
                    receivedRatio: 0.7,
                    arrivedCount: 1,
                    activeCount: 3,
                    deliveryRatio: 0.33
                ),
            ],
            recentOrders: [
                DashboardRecentOrder(
                    id: "BL-2604-018",
                    customerName: "林書宇",
                    customerInitials: "SY",
                    status: .shipping,
                    date: Date(timeIntervalSince1970: 1_777_161_600),
                    itemSummary: "Tamburins 香水 Chamo 50ml x1\nGentle Monster Her 02 x1",
                    categories: ["美妝"],
                    revenue: 11_800,
                    profit: 2_375
                ),
                DashboardRecentOrder(
                    id: "BL-2604-015",
                    customerName: "Joyce 黃",
                    customerInitials: "JH",
                    status: .quoting,
                    date: Date(timeIntervalSince1970: 1_776_729_600),
                    itemSummary: nil,
                    categories: [],
                    revenue: 0,
                    profit: -14_784
                ),
            ]
        )
    }
}

#endif

// MARK: - Internal Method

extension DashboardOverview {

    /// 大標題上方的日期文字，以計算統計的時間與時區呈現，和數字落在同一個月份
    ///
    /// - Parameter locale: App 選定、用於日期的 `locale`
    /// - Returns: 月、日與星期，例如「4月30日星期四」；不知道時區時為「—」
    func dateText(locale: Locale) -> String {
        guard let timeZone else {
            return "—"
        }
        var style = Date.FormatStyle.dateTime
            .locale(locale)
            .month(.wide)
            .day(.defaultDigits)
            .weekday(.wide)
        // 帳本一律以西曆劃分月份，日期標題也用西曆
        style.calendar = Calendar(identifier: .gregorian)
        style.timeZone = timeZone
        return calculatedAt.formatted(style)
    }

    /// 產生走勢圖的無障礙摘要，依首尾比較選擇上升、下降或持平的敘述
    ///
    /// - Parameter locale: App 選定、用於金額與敘述的 `locale`
    /// - Returns: 少於兩點時為無資料的標題 key，否則為帶點數與最低、最高獲利的敘述
    func sparklineSummary(locale: Locale) -> LocalizedStringResource {
        guard profitTrend.count > 1,
              let first = profitTrend.first,
              let last = profitTrend.last,
              let lowest = profitTrend.min(),
              let highest = profitTrend.max() else {
            return LocalizedStringResource("dashboard.overview.label.monthlyProfitTrend")
        }

        // 三個方向各自成句、不拼接片語：拼接的句子無法在其他語言正確重組
        let low = Decimal(lowest).formatted(.twd(locale: locale))
        let high = Decimal(highest).formatted(.twd(locale: locale))
        let count = profitTrend.count
        if last > first {
            return LocalizedStringResource(
                "dashboard.overview.accessibility.trendUp",
                defaultValue: "\(count)\(low)\(high)"
            )
        }
        if last < first {
            return LocalizedStringResource(
                "dashboard.overview.accessibility.trendDown",
                defaultValue: "\(count)\(low)\(high)"
            )
        }
        return LocalizedStringResource(
            "dashboard.overview.accessibility.trendFlat",
            defaultValue: "\(count)\(low)\(high)"
        )
    }
}
