//
//  DashboardHeroCard.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/10/5.
//

import LeoKit
import SwiftUI

/// 總覽的漸層 hero 卡：本月淨獲利、走勢圖與月目標進度
struct DashboardHeroCard: View {

    // MARK: - Properties

    /// 目前的動態字級；用來在無障礙字級下改為上下排列，並放寬淨獲利的縮小下限
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// App 根層依語言偏好注入的 `locale`
    @Environment(\.locale) private var locale

    /// 本月淨獲利、月目標與走勢的來源
    let overview: DashboardOverview

    // MARK: - Body

    /// 卡片骨架，由上而下是淨獲利摘要、走勢圖與月目標進度條
    var body: some View {
        VStack(alignment: .leading, spacing: LKSpacing.spacing12) {
            profitSummary

            sparkline

            goalProgressBar
        }
        .padding(LKSpacing.spacing16)
        .frame(maxWidth: .infinity, alignment: .leading)
        // 漸層上的文字固定使用白色
        .foregroundStyle(.white)
        // 使用低亮度漸層確保白字對比度
        .blHeroCardBackground()
        .blCardShadow()
        // 保留走勢圖與目標進度的個別朗讀內容
        // 淨獲利放入卡片值
        .accessibilityElement(children: .contain)
        .accessibilityValue(profitText)
        .accessibilityIdentifier(BLAccessibilityID.Dashboard.kpiTile(.netProfit))
    }
}

// MARK: - Private Views

private extension DashboardHeroCard {

    /// 本月淨獲利、與上月的變化率及訂單筆數
    var profitSummary: some View {
        VStack(alignment: .leading, spacing: LKSpacing.spacing4) {
            // 層級由字重與字級表達；不透明度降階會直接損害對比
            Text("dashboard.overview.label.monthNet")
                .font(LKFont.footnote.weight(.medium))

            profitText
                .blSingleLineAmount()
                .font(LKFont.display.weight(.bold))
                .monospacedDigit()

            detailLayout {
                Text(
                    overview.month.profitChange,
                    format: .monthOverMonth(.arrowPercent, locale: locale)
                )
                .font(LKFont.footnote)

                if !dynamicTypeSize.isAccessibilitySize {
                    Text(verbatim: "·")
                }

                Text(
                    LocalizedStringResource(
                        "dashboard.overview.label.orderCount",
                        defaultValue: "\(overview.month.orderCount)"
                    )
                )
                .font(LKFont.footnote)
            }
        }
    }

    /// 本月淨獲利的文字，獲利帶正負號、零不帶，沒有金額時為「—」
    var profitText: Text {
        Text(
            overview.month.profit,
            format: .optionalPlaceholder(
                .twd(locale: locale).sign(strategy: .always(showZero: false))
            )
        )
    }

    /// 近 12 個月的淨獲利走勢圖，圖表標題與資料點朗讀文字由元件依環境 `locale` 解析
    var sparkline: some View {
        BLSparkline(
            height: 36,
            data: overview.profitTrend,
            summary: overview.sparklineSummary(locale: locale),
            tint: .white
        )
    }

    /// 月目標進度條；使用者沒有設定目標時整列隱藏，輔助字級時改為垂直堆疊
    @ViewBuilder
    var goalProgressBar: some View {
        if let goal = overview.goal {
            let goalText = goal.percent.formatted(
                .goalProgress(goal: goal.amount, locale: locale)
            )

            detailLayout {
                // 軌道與文字固定使用白色
                ProgressView(value: goal.progress)
                    .progressViewStyle(
                        BLProgressViewStyle(tint: .white, track: .white.opacity(0.25))
                    )

                Text(verbatim: goalText)
                    .font(LKFont.labelSm)
                    .monospacedDigit()
                    .accessibilityIdentifier(BLAccessibilityID.Dashboard.monthlyGoalProgress)
            }
        }
    }
}

// MARK: - Private Method

private extension DashboardHeroCard {

    /// 卡片內成對內容的排列：一般字級左右並排，輔助使用的字級上下排列
    var detailLayout: AnyLayout {
        dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: LKSpacing.spacing4))
            : AnyLayout(HStackLayout(spacing: LKSpacing.spacing8))
    }
}

// MARK: - Preview

#if DEBUG

#Preview("hero 卡") {
    DashboardHeroCard(overview: .sample)
        .padding()
}

#endif
