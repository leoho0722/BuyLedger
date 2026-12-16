//
//  InsightsFeature.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/8/2.
//

import ComposableArchitecture
import Foundation

/// 分析分頁功能，提供唯讀資料與區間選擇
@Reducer
struct InsightsFeature {

    // MARK: - State

    /// 分析功能狀態
    @ObservableState
    struct State: Equatable {

        /// 訂單投影；由 ``RootFeature`` 與 ``OrdersFeature/State/orders`` 保持同步
        var orders: [LedgerOrder] = []

        /// 開團投影；由 ``RootFeature`` 與 ``CampaignFeature/State/campaigns`` 保持同步
        var campaigns: [Campaign] = []

        /// 訂單載入狀態
        var loadState: OrdersLoadState = .loading

        /// 目前選取的趨勢期間
        var insightsDateRange: InsightsDateRange = .twelveMonths

        /// 最近一次出現、重試或 Root 刷新時記錄的時間與行事曆，尚未記錄時為 `nil`
        var dateContext: InsightsDateContext?

        /// 依訂單、趨勢期間與記錄的日期脈絡計算的統計，尚未記錄日期時為 `nil`
        var stats: InsightsStats? {
            guard let dateContext else {
                return nil
            }
            return InsightsStats(
                orders: orders,
                range: insightsDateRange,
                referenceDate: dateContext.now,
                calendar: dateContext.calendar
            )
        }

        /// 依開團與訂單計算的每團毛利排行，與記錄的日期無關
        var campaignRanks: [CampaignProfitRank] {
            InsightsStats.campaignProfitRanking(campaigns: campaigns, orders: orders)
        }

        /// 依訂單與記錄的日期脈絡計算的下單熱力圖，尚未記錄日期時為 `nil`
        var heatmap: InsightsHeatmap? {
            guard let dateContext else {
                return nil
            }
            return InsightsHeatmap.make(
                orders: orders,
                referenceDate: dateContext.now,
                calendar: dateContext.calendar
            )
        }

        /// 分析畫面目前應顯示的內容，依載入狀態、日期脈絡與訂單決定
        var screenState: ScreenState {
            switch loadState {
            case .failed(let message):
                return .failed(message)

            case .loading:
                return .loading

            case .loaded:
                guard let stats, let heatmap else {
                    return .loading
                }
                guard !orders.isEmpty else {
                    return .empty
                }
                return .analytics(stats, heatmap)
            }
        }

        /// 分析畫面的內容狀態，`content` 只依此切換分支
        enum ScreenState: Equatable {

            /// 正在載入或尚未記錄日期，顯示載入骨架
            case loading

            /// 載入失敗，顯示失敗畫面與重試鈕
            ///
            /// - Parameter message: 失敗畫面顯示的訊息
            case failed(LocalizedStringResource)

            /// 已載入但沒有訂單，顯示空狀態
            case empty

            /// 已載入且有訂單，顯示分析內容
            ///
            /// - Parameters:
            ///   - insightsStats: 依記錄日期計算的統計
            ///   - insightsHeatmap: 依記錄日期計算的熱力圖
            case analytics(InsightsStats, InsightsHeatmap)
        }

        /// 成本圈狀圖的單一區段，金額已轉為 `Double` 並附上本地化金額描述
        struct CostSlice: Equatable, Identifiable, Sendable {

            /// 區段的種類，固定區塊與費用項目分開，識別值由它導出
            let kind: OrderSummary.CostKind

            /// 區段標題，固定區塊由畫面依環境 `locale` 解析，費用項目原樣顯示
            let title: InsightsCostSegment.Title

            /// 區段數值，供圈狀圖計算占比
            let value: Double

            /// 供輔助技術朗讀的本地化金額描述
            let valueDescription: String

            /// 畫面依此選擇區段顏色的語意色調
            let tone: InsightsCostSegment.Tone

            /// 以種類導出的識別字串，固定區塊與同名的費用項目不會相同
            var id: String {
                kind.identifier
            }
        }

        /// 把走勢段轉成長條圖資料，獲利由 `Decimal` 轉為 `Double` 供圖表使用
        ///
        /// - Parameters:
        ///   - buckets: 走勢段，保留原有順序
        ///   - locale: App 選定、用於金額描述的 `locale`
        /// - Returns: 與走勢段同順序的長條圖資料
        func trendBars(_ buckets: [InsightsTrendBucket], locale: Locale) -> [BLBarChartValue] {
            buckets.map {
                BLBarChartValue(
                    label: $0.label,
                    value: NSDecimalNumber(decimal: $0.profit).doubleValue,
                    valueDescription: $0.profit.formatted(.twd(locale: locale))
                )
            }
        }

        /// 把成本區塊轉成圈狀圖區段，金額轉為 `Double` 並附上本地化金額描述
        ///
        /// - Parameters:
        ///   - segments: 成本結構區塊，保留原有順序
        ///   - locale: App 選定、用於金額描述的 `locale`
        /// - Returns: 與成本區塊同順序的圈狀圖區段，顏色由畫面依語意色調決定
        func costDonutSlices(_ segments: [InsightsCostSegment], locale: Locale) -> [CostSlice] {
            segments.map {
                CostSlice(
                    kind: $0.kind,
                    title: $0.title,
                    value: NSDecimalNumber(decimal: $0.value).doubleValue,
                    valueDescription: $0.value.formatted(.twd(locale: locale)),
                    tone: $0.tone
                )
            }
        }

        /// 依記錄的行事曆與 App 語言取得由週一起排的 7 個星期縮寫
        ///
        /// - Parameter locale: App 選定的 `locale`
        /// - Returns: 由週一排到週日的星期縮寫；尚未記錄日期脈絡時為空陣列
        func weekdayLabels(locale: Locale) -> [String] {
            guard var localizedCalendar = dateContext?.calendar else {
                return []
            }
            localizedCalendar.locale = locale
            let symbols = localizedCalendar.veryShortStandaloneWeekdaySymbols
            return (0..<7).map {
                symbols[($0 + 1) % symbols.count]
            }
        }

        /// 以 Root 注入的現在時間與行事曆覆寫分析的日期脈絡，不論原本是否已記錄
        ///
        /// - Parameters:
        ///   - now: 注入的現在時間
        ///   - calendar: 注入的行事曆
        mutating func refreshDateContext(now: Date, calendar: Calendar) {
            dateContext = InsightsDateContext(now: now, calendar: calendar)
        }
    }

    // MARK: - Action

    /// 分析功能可處理的事件，依來源分為雙向繫結、畫面操作與交給根功能的意圖
    @CasePathable
    enum Action: BindableAction, Equatable {

        /// `SwiftUI` 雙向繫結事件 (分析區間 segmented picker)
        ///
        /// - Parameter action: 繫結的欄位與新值
        case binding(BindingAction<State>)

        /// 分析畫面送出的使用者操作
        ///
        /// - Parameter action: 實際的操作
        case view(View)

        /// 交給根功能處理的跨功能意圖
        ///
        /// - Parameter delegate: 要交給根功能的意圖
        case delegate(Delegate)

        /// 分析畫面送出的使用者操作
        @CasePathable
        enum View: Equatable {

            /// 畫面出現時觸發載入
            case task

            /// 使用者點擊載入失敗畫面的重試鈕
            case retryTapped

            /// 使用者點擊每團毛利排行的某一團，帶開團名稱
            ///
            /// - Parameter name: 開團名稱
            case campaignTapped(String)

            /// 使用者點擊類別排行的某個類別，帶類別名稱
            ///
            /// - Parameter name: 類別名稱
            case categoryTapped(String)
        }

        /// 分析頁可能發出的跨 feature 意圖
        @CasePathable
        enum Delegate: Equatable {

            /// 要求重新載入
            case refresh

            /// 使用者點擊每團毛利排行的某一團，帶開團名稱
            ///
            /// - Parameter name: 開團名稱
            case campaignTapped(String)

            /// 使用者點擊類別排行的某個類別，帶類別名稱
            ///
            /// - Parameter name: 類別名稱
            case categoryTapped(String)
        }
    }

    // MARK: - Dependencies

    /// 分析出現與重試時記錄的現在時間
    @Dependency(\.date) private var date

    /// 記錄日期脈絡所用的行事曆
    @Dependency(\.calendar) private var calendar

    // MARK: - Body

    /// 只負責組合 reducer，本畫面自己的邏輯在 `core(state:action:)`
    var body: some ReducerOf<Self> {
        BindingReducer()

        Reduce(core)
    }
}

// MARK: - Private Method

private extension InsightsFeature {

    /// 依收到的 `Action` 更新 `State`，畫面操作轉成交給根功能的意圖
    ///
    /// - Parameters:
    ///   - state: 目前的分析狀態，直接就地修改
    ///   - action: 這次收到的事件
    /// - Returns: 接下來要執行的 `Effect`，沒有就回 `.none`
    func core(state: inout State, action: Action) -> Effect<Action> {
        switch action {
        case .binding:
            return .none

        case .view(.task), .view(.retryTapped):
            state.refreshDateContext(now: date.now, calendar: calendar)
            return .send(.delegate(.refresh))

        case .view(.campaignTapped(let name)):
            return .send(.delegate(.campaignTapped(name)))

        case .view(.categoryTapped(let name)):
            return .send(.delegate(.categoryTapped(name)))

        case .delegate:
            return .none
        }
    }
}
