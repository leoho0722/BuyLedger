//
//  InsightsTrendCard.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/10/5.
//

import SwiftUI

/// 分析頁的淨獲利走勢卡，顯示期間標題、成長率、期間總獲利與長條圖
struct InsightsTrendCard: View {

    // MARK: - Properties

    /// App 根層依語言偏好注入的 `locale`
    @Environment(\.locale) private var locale

    /// 總獲利金額字級，隨 Dynamic Type 縮放 (以 `.title` 為基準)
    @ScaledMetric(relativeTo: .title) private var heroProfitSize: CGFloat = 28

    /// 走勢長條圖資料，30 天逐日、6 與 12 個月逐月
    let bars: [BLBarChartValue]

    /// 與上期比較的成長率文字 (已格式化)；沒有比較值時為 `nil`，由畫面顯示比較說明
    let delta: String?

    /// 目前選取的趨勢期間，決定卡片標題
    let range: InsightsDateRange

    /// 期間內淨獲利總和，讀不懂時為 `nil`，顯示「—」
    let totalProfit: Decimal?

    /// 相對上期的成長方向，決定成長率文字的顏色
    let trend: BLTrend

    // MARK: - Body

    /// 卡片骨架，由上而下是標題列、期間總獲利與走勢長條圖
    var body: some View {
        BLCard {
            VStack(alignment: .leading, spacing: BLSpacing.medium) {
                header

                profitText

                chart
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

// MARK: - Private Views

private extension InsightsTrendCard {

    /// 標題列：左側為期間標題，右側為與上期比較的成長率
    var header: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(range.trendCardTitle)
                .font(BLTypographyStyle.subhead.font.weight(.medium))
                .foregroundStyle(.blSecondaryLabel)

            Spacer()

            deltaText
                .font(BLTypographyStyle.subhead.font.weight(.semibold))
                .foregroundStyle(deltaColor)
        }
    }

    /// 成長率文字：有比較值時為格式化後的百分比，沒有時顯示比較說明
    @ViewBuilder
    var deltaText: some View {
        if let delta {
            Text(verbatim: delta)
        } else {
            Text("insights.chart.label.comparison")
        }
    }

    /// 期間內的淨獲利金額，朗讀內容與顯示金額相同
    var profitText: some View {
        Text(verbatim: totalProfitText)
            .font(.system(size: heroProfitSize, weight: .bold))
            .monospacedDigit()
            .foregroundStyle(.blLabel)
            .accessibilityValue(Text(verbatim: totalProfitText))
            .accessibilityIdentifier(BLAccessibilityID.Insights.trendTotalProfit)
    }

    /// 走勢長條圖，圖表標題由元件依環境 `locale` 解析預設文字
    var chart: some View {
        BLBarChart(height: 200, data: bars, isScrollEnabled: true)
            .accessibilityIdentifier(BLAccessibilityID.Insights.trendChart)
    }
}

// MARK: - Private Method

private extension InsightsTrendCard {

    /// 期間內淨獲利總和的顯示文字
    var totalProfitText: String {
        OptionalPlaceholderFormatStyle(.twd(locale: locale)).format(totalProfit)
    }

    /// 成長率文字的顏色：上升為綠色、下降為紅色、沒有比較值為三級文字色
    var deltaColor: Color {
        switch trend {
        case .up:
            .blGreen

        case .down:
            .blRed

        case .unavailable:
            .blTertiaryLabel
        }
    }
}

// MARK: - Preview

#Preview("走勢") {
    let delta = "↑ 18.5%"
    InsightsTrendCard(
        bars: [
            BLBarChartValue(label: "4 月", value: 1_200, valueDescription: "NT$1,200"),
            BLBarChartValue(label: "5 月", value: 2_800, valueDescription: "NT$2,800"),
            BLBarChartValue(label: "6 月", value: 1_900, valueDescription: "NT$1,900"),
        ],
        delta: delta,
        range: .sixMonths,
        totalProfit: 5_900,
        trend: .up
    )
    .padding()
}
