//
//  InsightsView.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/5/1.
//

import BuyLedgerSharedPresentation
import SwiftUI

/// 分析分頁的主要畫面
struct InsightsView: View {

    // MARK: - Properties

    /// App 根層依語言偏好注入的 `locale`
    @Environment(\.locale) private var locale

    /// 骨架中期間選擇器的高度，隨字級縮放
    @ScaledMetric private var rangePlaceholderHeight: CGFloat = 32

    /// 骨架中排行卡的高度，隨字級縮放
    @ScaledMetric private var rankingPlaceholderHeight: CGFloat = 220

    /// 骨架中走勢卡的高度，隨字級縮放
    @ScaledMetric private var trendPlaceholderHeight: CGFloat = 280

    /// 畫面顯示的值
    let viewState: InsightsViewState

    /// 把使用者的操作交給分析頁的共用 Store
    let send: @MainActor (_ intent: any SharedPresentation.insights.InsightsIntent) -> Void

    /// App 目前選用的顯示語系
    let language: AppLanguage

    // MARK: - Body

    /// 畫面骨架：導覽堆疊內顯示依畫面狀態切換的主體，出現時載入資料，標題為「分析」
    var body: some View {
        NavigationStack {
            content
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(.blBackground)
                .rootNavigationTitle("orders.filter.title.insights", language: language)
        }
        .task {
            // 掛在穩定的堆疊上且只送出意圖，避免分支互換時重跑或離開畫面時取消讀取
            send(SharedPresentation.insights.InsightsIntent.ScreenAppeared.shared)
        }
    }
}

// MARK: - Private Views

private extension InsightsView {

    /// 依讀取結果切換的主體：載入骨架、載入失敗、空狀態或分析內容
    var content: some View {
        Group {
            switch viewState.content {
            case .loading:
                loadingPlaceholder

            case .failed(let message):
                BLLoadFailureView(
                    message: message,
                    onRetry: {
                        send(SharedPresentation.insights.InsightsIntent.RetryRequested.shared)
                    },
                    retryIdentifier: BLAccessibilityID.Insights.loadFailureRetryButton
                )
                .accessibilityIdentifier(BLAccessibilityID.Insights.loadFailure)

            case .empty:
                emptyState

            case .analytics(let analytics):
                analyticsContent(analytics)
            }
        }
    }

    /// 讀取帳本或第一次計算期間顯示的骨架
    var loadingPlaceholder: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: BLSpacing.large) {
                RoundedRectangle(cornerRadius: BLRadius.small, style: .continuous)
                    .frame(height: rangePlaceholderHeight)
                    .foregroundStyle(.blFillQuaternary)

                RoundedRectangle(cornerRadius: BLRadius.large, style: .continuous)
                    .frame(height: trendPlaceholderHeight)
                    .foregroundStyle(.blFillTertiary)

                RoundedRectangle(cornerRadius: BLRadius.large, style: .continuous)
                    .frame(height: rankingPlaceholderHeight)
                    .foregroundStyle(.blFillQuaternary)

                RoundedRectangle(cornerRadius: BLRadius.large, style: .continuous)
                    .frame(height: rankingPlaceholderHeight)
                    .foregroundStyle(.blFillQuaternary)

                RoundedRectangle(cornerRadius: BLRadius.large, style: .continuous)
                    .frame(height: rankingPlaceholderHeight)
                    .foregroundStyle(.blFillQuaternary)
            }
            .padding(.horizontal, BLSpacing.large)
            .padding(.vertical, BLSpacing.large)
        }
        .blReadableScrollContent(.chart)
        .overlay {
            BLDelayedProgressView()
        }
        .scrollDisabled(true)
        .accessibilityElement()
        .accessibilityLabel(Text("common.action.label.loading"))
        .accessibilityIdentifier(BLAccessibilityID.Insights.loading)
    }

    /// 沒有訂單時的空狀態，引導使用者先建立訂單
    var emptyState: some View {
        ContentUnavailableView {
            Label("insights.chart.label.enoughDataInsights", systemImage: "chart.bar.xaxis")
        } description: {
            Text("insights.chart.message.addFewOrders")
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .accessibilityIdentifier(BLAccessibilityID.Insights.emptyState)
    }

    /// 組出有分析資料時的完整內容：期間選擇器與各張分析卡片
    ///
    /// - Parameter analytics: 以同一個期間與時間計算的分析統計
    /// - Returns: 可捲動的分析內容
    func analyticsContent(_ analytics: InsightsAnalytics) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: BLSpacing.large) {
                rangePicker

                trendCard(analytics)

                breakdownGrid(analytics)

                campaignProfitCard(ranks: analytics.campaignRanks)

                InsightsHeatmapCard(
                    heatmap: analytics.heatmap,
                    weekdayLabels: analytics.heatmap.weekdayLabels(locale: locale)
                )
            }
            .padding(.horizontal, BLSpacing.large)
            .padding(.vertical, BLSpacing.large)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .blReadableScrollContent(.chart)
        .accessibilityIdentifier(BLAccessibilityID.Insights.root)
    }

    /// 期間選擇器，切換走勢卡統計的期間
    var rangePicker: some View {
        // segmented picker 的選項無法個別掛 identifier，identifier 掛在 `Picker` 本體，測試端依宣告順序點選選項
        Picker("orders.list.label.period", selection: selectedRange) {
            ForEach(InsightsDateRange.allCases) {
                Text($0.title)
                    .tag($0)
            }
        }
        .pickerStyle(.segmented)
        .accessibilityIdentifier(BLAccessibilityID.Insights.rangePicker)
    }

    /// 組出走勢卡，顯示統計期間的淨獲利與成長率
    ///
    /// - Parameter analytics: 已計算的分析資料
    /// - Returns: 走勢卡
    func trendCard(_ analytics: InsightsAnalytics) -> some View {
        InsightsTrendCard(
            bars: analytics.trendBars(locale: locale),
            delta: analytics.profitChangeText(locale: locale),
            // 標題用統計的期間：剛切換期間、還沒算完時，標題仍和數字一致
            range: analytics.range,
            totalProfit: analytics.totalProfit,
            trend: analytics.profitTrend
        )
    }

    /// 固定先顯示類別排行，再顯示成本結構
    ///
    /// - Parameter analytics: 已計算的分析資料
    /// - Returns: 兩張卡的排列
    func breakdownGrid(_ analytics: InsightsAnalytics) -> some View {
        VStack(spacing: BLSpacing.medium) {
            categoryCard(analytics)

            costStructureCard(analytics)
        }
    }

    /// 組出類別排行卡，點擊一列會要求查看該類別的訂單
    ///
    /// - Parameter analytics: 已計算的分析資料
    /// - Returns: 類別排行卡
    func categoryCard(_ analytics: InsightsAnalytics) -> some View {
        InsightsCategoryCard(categories: analytics.categories) {
            send(SharedPresentation.insights.InsightsIntent.CategoryTapped(name: $0))
        }
    }

    /// 組出成本結構卡，以圈狀圖與圖例呈現各項成本占總成本的比例
    ///
    /// - Parameter analytics: 已計算的分析資料
    /// - Returns: 圈狀圖加圖例的成本結構卡
    func costStructureCard(_ analytics: InsightsAnalytics) -> some View {
        InsightsCostStructureCard(
            slices: analytics.costSlices(locale: locale),
            totalCost: analytics.totalCost
        )
    }

    /// 組出每團毛利排行卡；沒有可排行的開團時隱藏，點擊一列會要求查看該開團
    ///
    /// - Parameter ranks: 依開團與訂單算出的每團毛利排行
    /// - Returns: 開團毛利排行卡，無資料時為空
    @ViewBuilder
    func campaignProfitCard(ranks: [CampaignProfitRank]) -> some View {
        if !ranks.isEmpty {
            InsightsCampaignProfitCard(
                onCampaignTapped: {
                    send(SharedPresentation.insights.InsightsIntent.CampaignTapped(name: $0))
                },
                ranks: ranks
            )
        }
    }
}

// MARK: - Private Method

private extension InsightsView {

    /// 期間選擇器的綁定，讀取已生效的期間，選取時只送出意圖
    var selectedRange: Binding<InsightsDateRange> {
        Binding {
            viewState.selectedRange
        } set: {
            send(SharedPresentation.insights.InsightsIntent.RangeSelected(range: $0.sharedRange))
        }
    }
}

// MARK: - Preview

#if DEBUG

#Preview("orders.filter.title.insights") {
    InsightsView(viewState: .sample, send: { _ in }, language: .traditionalChinese)
}

#endif

#Preview("common.action.label.loading") {
    InsightsView(
        viewState: InsightsViewState(selectedRange: .twelveMonths, content: .loading),
        send: { _ in },
        language: .traditionalChinese
    )
}

#Preview("載入失敗") {
    InsightsView(
        viewState: InsightsViewState(
            selectedRange: .twelveMonths,
            content: .failed("orders.general.message.ordersLoadedTry")
        ),
        send: { _ in },
        language: .traditionalChinese
    )
}

#Preview("首次使用") {
    InsightsView(
        viewState: InsightsViewState(selectedRange: .twelveMonths, content: .empty),
        send: { _ in },
        language: .traditionalChinese
    )
}
