//
//  DashboardViewStateTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedCoreModel
import BuyLedgerSharedPresentation
import Foundation
import Testing

@testable import BuyLedger

/// `DashboardViewState` 的單元測試，涵蓋共用狀態的對映與讀不懂的欄位
@MainActor
struct DashboardViewStateTests {

    // MARK: - Properties

    /// 收下讀不懂的欄位紀錄
    private let faults = EventLog()

    /// 測試使用的讀取器，紀錄寫進 `faults`
    private let reader: SharedFieldReader

    // MARK: - Init

    /// 建立把紀錄寫進 `faults` 的讀取器
    init() {
        let faults = faults
        reader = SharedFieldReader(screenName: "總覽頁", record: { faults.append($0) })
    }

    // spectra-scenario: honest-state-feedback / Dashboard surfaces an order load failure
    /// 驗證還沒有統計的三種讀取結果各對映成一種畫面，讀取失敗時帶著要顯示的訊息
    ///
    /// - Parameter scenario: 讀取結果與預期畫面
    @Test(
        "讀取中、失敗與沒有訂單各顯示對應的畫面",
        arguments: ScreenStateScenario.allCases
    )
    func init_各種讀取結果_對映成對應畫面(scenario: ScreenStateScenario) {
        // Given
        let state = makeState(for: scenario)

        // When
        let viewState = DashboardViewState(state, reader: .failingOnUnreadable)

        // Then
        #expect(viewState.screenState == scenario.expectedScreenState)
    }

    /// 驗證統計、月目標、開團與近期訂單的每個欄位都對映到畫面值，沒有讀不懂的欄位
    @Test("總覽統計的每個欄位逐一對映")
    func init_總覽統計_欄位逐一對映() {
        // Given
        let state = SharedPresentation.dashboard.DashboardState(
            content: makeOverview(),
            activeOrderCount: 9
        )

        // When
        let viewState = DashboardViewState(state, reader: reader)

        // Then
        #expect(viewState.screenState == .overview(makeExpectedOverview()))
        #expect(viewState.activeOrderCount == 9)
        #expect(faults.events == [])
    }

    /// 驗證沒有上月資料、沒有月目標與沒有商品時都沒有值，而且不當成讀不懂的欄位
    @Test("可以沒有值的欄位沒有值時不寫紀錄")
    func init_可以沒有值的欄位_沒有值且不寫紀錄() {
        // Given
        let state = SharedPresentation.dashboard.DashboardState(
            content: makeOverview(
                month: makeMonth(changes: nil),
                goal: nil,
                recentOrders: [makeRecentOrder(itemSummary: nil)]
            ),
            activeOrderCount: 0
        )

        // When
        let viewState = DashboardViewState(state, reader: reader)

        // Then
        guard case .overview(let overview) = viewState.content else {
            Issue.record("沒有對映成總覽統計")
            return
        }
        #expect(overview.goal == nil)
        #expect(overview.month.revenueChange == nil)
        #expect(overview.month.costChange == nil)
        #expect(overview.month.profitChange == nil)
        #expect(overview.month.marginChange == nil)
        #expect(overview.recentOrders.map(\.itemSummary) == [nil])
        #expect(faults.events == [])
    }

    /// 驗證任何一個金額或比例的字串格式錯誤時，那個欄位沒有值而不是 0，並記一筆只有欄位名稱的紀錄
    ///
    /// - Parameter field: 格式錯誤的欄位
    @Test("金額格式錯誤時沒有值，紀錄只寫欄位名稱", arguments: AmountField.allCases)
    func init_金額格式錯誤_沒有值並只記欄位名稱(field: AmountField) {
        // Given
        let state = SharedPresentation.dashboard.DashboardState(
            content: makeOverview(malformedField: field),
            activeOrderCount: 0
        )

        // When
        let viewState = DashboardViewState(state, reader: reader)

        // Then
        guard case .overview(let overview) = viewState.content else {
            Issue.record("沒有對映成總覽統計")
            return
        }
        #expect(field.value(in: overview) == nil)
        #expect(faults.events == ["總覽頁的欄位讀不懂：\(field.rawValue)"])
    }

    /// 驗證系統不認得時區識別碼時沒有時區，並記一筆只有欄位名稱的紀錄
    @Test("不認得的時區沒有值，紀錄只寫欄位名稱")
    func init_不認得的時區_沒有時區並只記欄位名稱() {
        // Given
        let state = SharedPresentation.dashboard.DashboardState(
            content: makeOverview(timeZoneID: "Mars/Olympus"),
            activeOrderCount: 0
        )

        // When
        let viewState = DashboardViewState(state, reader: reader)

        // Then
        guard case .overview(let overview) = viewState.content else {
            Issue.record("沒有對映成總覽統計")
            return
        }
        #expect(overview.timeZone == nil)
        #expect(faults.events == ["總覽頁的欄位讀不懂：timeZoneId"])
    }
}

// MARK: - Nested Types

extension DashboardViewStateTests {

    /// 一種讀取結果與預期畫面
    enum ScreenStateScenario: CaseIterable, Sendable {

        /// 還沒有讀到訂單
        case loading

        /// 第一次讀取就失敗
        case failed

        /// 讀完沒有任何訂單
        case noOrders
    }

    /// 以字串交出的金額與比例，原始值是紀錄裡的欄位名稱
    enum AmountField: String, CaseIterable, Sendable {

        /// 本月營業額
        case revenue

        /// 本月成本
        case cost

        /// 本月淨獲利
        case profit

        /// 本月毛利率
        case margin

        /// 營業額相對上月的成長率
        case revenueChange

        /// 成本相對上月的成長率
        case costChange

        /// 淨獲利相對上月的成長率
        case profitChange

        /// 毛利率和上月的差
        case marginChange

        /// 月目標金額
        case goalAmount = "goal.amount"

        /// 開團的應收金額
        case receivables = "ongoingCampaigns.receivables"

        /// 開團的已收金額
        case receivedAmount = "ongoingCampaigns.receivedAmount"

        /// 近期訂單的實際收款
        case orderRevenue = "recentOrders.revenue"

        /// 近期訂單的獲利
        case orderProfit = "recentOrders.profit"
    }
}

private extension DashboardViewStateTests.ScreenStateScenario {

    /// 預期顯示的畫面
    var expectedScreenState: DashboardViewState.ScreenState {
        switch self {
        case .loading:
            .loading

        case .failed:
            .failed("orders.general.message.ordersLoadFailed")

        case .noOrders:
            .onboarding
        }
    }
}

private extension DashboardViewStateTests.AmountField {

    /// 取出對映之後的值
    ///
    /// - Parameter overview: 對映之後的總覽統計，只有一個開團與一筆近期訂單
    /// - Returns: 這個欄位的值
    func value(in overview: DashboardOverview) -> Decimal? {
        switch self {
        case .revenue:
            overview.month.revenue

        case .cost:
            overview.month.cost

        case .profit:
            overview.month.profit

        case .margin:
            overview.month.margin

        case .revenueChange:
            overview.month.revenueChange

        case .costChange:
            overview.month.costChange

        case .profitChange:
            overview.month.profitChange

        case .marginChange:
            overview.month.marginChange

        case .goalAmount:
            overview.goal?.amount

        case .receivables:
            overview.ongoingCampaigns.first?.receivables

        case .receivedAmount:
            overview.ongoingCampaigns.first?.receivedAmount

        case .orderRevenue:
            overview.recentOrders.first?.revenue

        case .orderProfit:
            overview.recentOrders.first?.profit
        }
    }
}

// MARK: - Private Method

private extension DashboardViewStateTests {

    /// 建立情境對應的共用模組狀態
    ///
    /// - Parameter scenario: 讀取結果
    /// - Returns: 共用模組的總覽頁狀態
    func makeState(
        for scenario: ScreenStateScenario
    ) -> SharedPresentation.dashboard.DashboardState {
        switch scenario {
        case .loading:
            SharedPresentation.dashboard.DashboardState(
                content: SharedPresentation.dashboard.DashboardContent.Loading.shared,
                activeOrderCount: 0
            )

        case .failed:
            SharedPresentation.dashboard.DashboardState(
                content: SharedPresentation.dashboard.DashboardContent.Failed.shared,
                activeOrderCount: 0
            )

        case .noOrders:
            SharedPresentation.dashboard.DashboardState(
                content: SharedPresentation.dashboard.DashboardContent.Onboarding.shared,
                activeOrderCount: 0
            )
        }
    }

    /// 建立只有一個欄位格式錯誤的總覽統計
    ///
    /// - Parameter malformedField: 格式錯誤的欄位
    /// - Returns: 共用模組的總覽統計
    func makeOverview(
        malformedField: AmountField
    ) -> SharedPresentation.dashboard.DashboardContent.Overview {
        // 指定的欄位換成格式錯誤的字串，其他欄位照原樣
        let amount: (String, AmountField) -> String = { text, field in
            field == malformedField ? "1,5" : text
        }
        return makeOverview(
            month: SharedPresentation.dashboard.DashboardMonth(
                revenue: amount("1000", .revenue),
                cost: amount("600", .cost),
                profit: amount("400", .profit),
                margin: amount("0.4", .margin),
                orderCount: 1,
                revenueChange: amount("0.25", .revenueChange),
                costChange: amount("0.5", .costChange),
                profitChange: amount("0.1", .profitChange),
                marginChange: amount("0.05", .marginChange)
            ),
            goal: SharedPresentation.dashboard.DashboardGoal(
                amount: amount("80000", .goalAmount),
                progress: 0,
                percent: 0
            ),
            ongoingCampaigns: [
                makeCampaign(
                    receivables: amount("900", .receivables),
                    receivedAmount: amount("300", .receivedAmount)
                ),
            ],
            recentOrders: [
                makeRecentOrder(
                    revenue: amount("1000", .orderRevenue),
                    profit: amount("400", .orderProfit)
                ),
            ]
        )
    }

    /// 建立總覽統計，沒有指定的部分使用和 `makeExpectedOverview()` 對應的值
    ///
    /// - Parameters:
    ///   - timeZoneID: 計算採用的時區識別碼
    ///   - month: 本月的金額與筆數，`nil` 時使用預設的值
    ///   - goal: 月目標與進度
    ///   - ongoingCampaigns: 進行中的開團，`nil` 時使用預設的一個
    ///   - recentOrders: 近期訂單，`nil` 時使用預設的一筆
    /// - Returns: 共用模組的總覽統計
    func makeOverview(
        timeZoneID: String = "Asia/Taipei",
        month: SharedPresentation.dashboard.DashboardMonth? = nil,
        goal: SharedPresentation.dashboard.DashboardGoal? = SharedPresentation.dashboard
            .DashboardGoal(amount: "80000", progress: 0.005, percent: 1),
        ongoingCampaigns: [SharedPresentation.dashboard.OngoingCampaignItem]? = nil,
        recentOrders: [SharedPresentation.dashboard.RecentOrderItem]? = nil
    ) -> SharedPresentation.dashboard.DashboardContent.Overview {
        SharedPresentation.dashboard.DashboardContent.Overview(
            calculatedAtEpochMillis: 1_777_507_200_000,
            timeZoneId: timeZoneID,
            month: month ?? makeMonth(changes: ["0.25", "-0.5", "1.75", "-0.05"]),
            activeOrderCount: 4,
            goal: goal,
            profitTrend: [0, 120.5, -30],
            ongoingCampaigns: ongoingCampaigns ?? [makeCampaign()],
            recentOrders: recentOrders ?? [makeRecentOrder()]
        )
    }

    /// 建立本月的金額與筆數
    ///
    /// - Parameter changes: 依序是營業額、成本、淨獲利與毛利率和上月的比較；沒有上月資料時為 `nil`
    /// - Returns: 共用模組的本月統計
    func makeMonth(changes: [String]?) -> SharedPresentation.dashboard.DashboardMonth {
        SharedPresentation.dashboard.DashboardMonth(
            revenue: "1000.5",
            cost: "600.25",
            profit: "400.25",
            margin: "0.400049975",
            orderCount: 7,
            revenueChange: changes?[0],
            costChange: changes?[1],
            profitChange: changes?[2],
            marginChange: changes?[3]
        )
    }

    /// 建立一個進行中的開團
    ///
    /// - Parameters:
    ///   - receivables: 應收金額的字串
    ///   - receivedAmount: 已收金額的字串
    /// - Returns: 共用模組的開團彙總
    func makeCampaign(
        receivables: String = "900.75",
        receivedAmount: String = "300.25"
    ) -> SharedPresentation.dashboard.OngoingCampaignItem {
        SharedPresentation.dashboard.OngoingCampaignItem(
            id: "C1",
            name: "四月韓國團",
            orderCount: 3,
            receivables: receivables,
            receivedAmount: receivedAmount,
            receivedRatio: 0.3,
            arrivedCount: 1,
            expectedArrivalCount: 2,
            arrivalRatio: 0.5
        )
    }

    /// 建立一筆近期訂單
    ///
    /// - Parameters:
    ///   - itemSummary: 商品摘要，沒有商品時為 `nil`
    ///   - revenue: 實際收款的字串
    ///   - profit: 獲利的字串
    /// - Returns: 共用模組的近期訂單
    func makeRecentOrder(
        itemSummary: String? = "香水 x1",
        revenue: String = "1000.5",
        profit: String = "-20.5"
    ) -> SharedPresentation.dashboard.RecentOrderItem {
        SharedPresentation.dashboard.RecentOrderItem(
            id: "A1",
            customerName: "林小明",
            status: .SHIPPING,
            orderedAtEpochMillis: 1_777_161_600_000,
            itemSummary: itemSummary,
            categories: ["美妝", "服飾"],
            revenue: revenue,
            profit: profit
        )
    }

    /// 建立 `makeOverview()` 預設的統計對映之後的值
    ///
    /// - Returns: 預期的總覽統計
    func makeExpectedOverview() -> DashboardOverview {
        DashboardOverview(
            calculatedAt: Date(timeIntervalSince1970: 1_777_507_200),
            timeZone: TimeZone(identifier: "Asia/Taipei"),
            month: DashboardMonth(
                revenue: Decimal(literal: "1000.5"),
                cost: Decimal(literal: "600.25"),
                profit: Decimal(literal: "400.25"),
                margin: Decimal(literal: "0.400049975"),
                orderCount: 7,
                revenueChange: Decimal(literal: "0.25"),
                costChange: Decimal(literal: "-0.5"),
                profitChange: Decimal(literal: "1.75"),
                marginChange: Decimal(literal: "-0.05")
            ),
            activeOrderCount: 4,
            goal: DashboardGoal(amount: 80_000, progress: 0.005, percent: 1),
            profitTrend: [0, 120.5, -30],
            ongoingCampaigns: [
                DashboardOngoingCampaign(
                    id: "C1",
                    name: "四月韓國團",
                    orderCount: 3,
                    receivables: Decimal(literal: "900.75"),
                    receivedAmount: Decimal(literal: "300.25"),
                    receivedRatio: 0.3,
                    arrivedCount: 1,
                    expectedArrivalCount: 2,
                    arrivalRatio: 0.5
                ),
            ],
            recentOrders: [
                DashboardRecentOrder(
                    id: "A1",
                    customerName: "林小明",
                    status: .shipping,
                    date: Date(timeIntervalSince1970: 1_777_161_600),
                    itemSummary: "香水 x1",
                    categories: ["美妝", "服飾"],
                    revenue: Decimal(literal: "1000.5"),
                    profit: Decimal(literal: "-20.5")
                ),
            ]
        )
    }
}
