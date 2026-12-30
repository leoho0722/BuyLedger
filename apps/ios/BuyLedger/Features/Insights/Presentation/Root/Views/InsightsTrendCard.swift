//
//  InsightsTrendCard.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/10/5.
//

import LeoKit
import SwiftUI

/// 分析頁的淨獲利走勢卡，顯示期間標題、成長率、期間總獲利與長條圖
struct InsightsTrendCard: View {

    // MARK: - Properties

    /// 目前的動態字級，無障礙字級時期間標題與成長率上下排列
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// App 根層依語言偏好注入的 `locale`
    @Environment(\.locale) private var locale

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
        LKCard {
            VStack(alignment: .leading, spacing: LKSpacing.spacing12) {
                header

                profitText

                chart
            }
        }
    }
}

// MARK: - Private Views

private extension InsightsTrendCard {

    /// 標題列：期間標題與成長率，標準字級分列左右兩端，無障礙字級時上下排列
    var header: some View {
        headerLayout {
            Text(range.trendCardTitle)
                .font(LKFont.subhead.weight(.medium))
                .foregroundStyle(LKColor.textSecondary)

            if !dynamicTypeSize.isAccessibilitySize {
                Spacer()
            }

            deltaText
                .font(LKFont.label)
                .foregroundStyle(deltaColor)
        }
    }

    /// 成長率文字：有比較值時為格式化後的百分比，沒有時顯示比較說明
    @ViewBuilder
    var deltaText: some View {
        if let delta {
            Text(verbatim: delta)
        } else {
            Text("insights.chart.label.noComparison")
        }
    }

    /// 期間內的淨獲利金額，朗讀內容與顯示金額相同
    var profitText: some View {
        Text(verbatim: totalProfitText)
            .blSingleLineAmount()
            .font(LKFont.title1.weight(.bold))
            .monospacedDigit()
            .foregroundStyle(LKColor.textPrimary)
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

    /// 標題列的排列版面，標準字級橫排，無障礙字級時成長率另起一列
    var headerLayout: AnyLayout {
        dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: LKSpacing.spacing0))
            : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: LKSpacing.spacing8))
    }

    /// 期間內淨獲利總和的顯示文字
    var totalProfitText: String {
        OptionalPlaceholderFormatStyle(.twd(locale: locale)).format(totalProfit)
    }

    /// 成長率文字的顏色：上升為成功色、下降為危險色、沒有比較值為次要文字色
    var deltaColor: Color {
        switch trend {
        case .up:
            LKColor.successInk

        case .down:
            LKColor.dangerInk

        case .unavailable:
            LKColor.textSecondary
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
