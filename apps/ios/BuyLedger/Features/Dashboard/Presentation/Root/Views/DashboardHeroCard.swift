//
//  DashboardHeroCard.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/10/5.
//

import SwiftUI

/// 總覽的漸層 hero 卡：本月淨獲利、走勢圖與月目標進度
struct DashboardHeroCard: View {

    // MARK: - Properties

    /// 目前的動態字級；用來在無障礙字級下允許淨獲利換行
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// App 根層依語言偏好注入的 `locale`
    @Environment(\.locale) private var locale

    /// hero 淨獲利金額字級，隨 Dynamic Type 縮放 (以 `.largeTitle` 為基準)
    @ScaledMetric(relativeTo: .largeTitle) private var heroProfitSize: CGFloat = 36

    /// 走勢圖的無障礙摘要，由 `DashboardFeature.State.sparklineSummary(_:locale:)` 提供
    let sparklineSummary: LocalizedStringResource

    /// 已計算的本月統計
    let stats: DashboardStats

    // MARK: - Body

    /// 卡片骨架，由上而下是淨獲利摘要、走勢圖與月目標進度條
    var body: some View {
        VStack(alignment: .leading, spacing: BLSpacing.medium) {
            profitSummary

            sparkline

            goalProgressBar
        }
        .padding(BLSpacing.large)
        .frame(maxWidth: .infinity, alignment: .leading)
        // 漸層上的文字固定使用白色
        .foregroundStyle(.white)
        // 使用低亮度漸層確保白字對比度
        .blHeroCardBackground()
        .blCardShadow()
        // 保留走勢圖與目標進度的個別朗讀內容
        // 淨獲利放入卡片值
        .accessibilityElement(children: .contain)
        .accessibilityValue(
            Text(
                stats.profit,
                format: .twd(locale: locale).sign(strategy: .always(showZero: false))
            )
        )
        .accessibilityIdentifier(BLAccessibilityID.Dashboard.kpiTile(.netProfit))
    }
}

// MARK: - Private Views

private extension DashboardHeroCard {

    /// 本月淨獲利、與上月的變化率及訂單筆數
    var profitSummary: some View {
        VStack(alignment: .leading, spacing: BLSpacing.extraSmall) {
            // 層級由字重與字級表達；不透明度降階會直接損害對比
            Text("dashboard.overview.label.monthNet")
                .font(BLTypographyStyle.footnote.font.weight(.medium))

            Text(
                stats.profit,
                format: .twd(locale: locale).sign(strategy: .always(showZero: false))
            )
            // 無障礙字級允許換行，保留使用者設定的字級
            .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 1)
            .minimumScaleFactor(dynamicTypeSize.isAccessibilitySize ? 1 : 0.7)
            .font(.system(size: heroProfitSize, weight: .bold))
            .monospacedDigit()

            HStack(spacing: BLSpacing.small) {
                Text(stats.profitDelta, format: .monthOverMonth(.arrowPercent, locale: locale))
                    .blTextStyle(.footnote)

                Text(verbatim: "·")

                Text(
                    LocalizedStringResource(
                        "dashboard.overview.label.orderCount",
                        defaultValue: "\(stats.orderCount)"
                    )
                )
                .blTextStyle(.footnote)
            }
        }
    }

    /// 近 12 個月的淨獲利走勢圖，圖表標題與資料點朗讀文字由元件依環境 `locale` 解析
    var sparkline: some View {
        BLSparkline(
            height: 36,
            data: stats.sparkline,
            summary: sparklineSummary,
            tint: .white
        )
    }

    /// 月目標進度條；目標為 0 (使用者未設定) 時整列隱藏，輔助字級時改為垂直堆疊
    @ViewBuilder
    var goalProgressBar: some View {
        if stats.goal > 0 {
            let goalText = stats.goalPercent.formatted(
                .goalProgress(goal: stats.goal, locale: locale)
            )
            let layout = dynamicTypeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(alignment: .leading, spacing: BLSpacing.extraSmall))
                : AnyLayout(HStackLayout(spacing: BLSpacing.small))

            layout {
                // 軌道與文字固定使用白色
                ProgressView(value: stats.goalProgress)
                    .progressViewStyle(
                        BLProgressViewStyle(tint: .white, track: .white.opacity(0.25))
                    )

                Text(verbatim: goalText)
                    .font(BLTypographyStyle.caption.font.weight(.semibold))
                    .monospacedDigit()
            }
        }
    }
}

// MARK: - Preview

#Preview("hero 卡") {
    let stats = DashboardStats(
        orders: LedgerOrder.sampleOrders,
        monthlyGoal: 80_000,
        referenceDate: LedgerOrder.sampleOrders[0].date,
        calendar: Calendar(identifier: .gregorian)
    )
    return DashboardHeroCard(
        sparklineSummary: DashboardFeature.State().sparklineSummary(
            stats.sparkline,
            locale: AppLanguage.traditionalChinese.locale
        ),
        stats: stats
    )
    .padding()
}
