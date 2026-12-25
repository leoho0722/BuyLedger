//
//  InsightsCategoryCard.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/10/5.
//

import LeoKit
import SwiftUI

/// 分析頁的類別排行卡，依獲利由高到低列出類別，點擊一列會通知呼叫端查看該類別的訂單
struct InsightsCategoryCard: View {

    // MARK: - Properties

    /// 目前的動態字級，無障礙字級時類別名稱與金額上下排列
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// App 根層依語言偏好注入的 `locale`
    @Environment(\.locale) private var locale

    /// 依獲利由高到低排列的類別
    let categories: [InsightsCategory]

    /// 點擊類別列的動作，帶類別名稱
    let onCategoryTapped: (String) -> Void

    // MARK: - Body

    /// 卡片骨架，由上而下是標題與類別排行列，沒有類別資料時改顯示提示
    var body: some View {
        LKCard {
            VStack(alignment: .leading, spacing: LKSpacing.spacing12) {
                title

                if categories.isEmpty {
                    emptyState
                } else {
                    rankRows
                }
            }
        }
    }
}

// MARK: - Private Views

private extension InsightsCategoryCard {

    /// 固定顯示「類別排行」的卡片標題
    var title: some View {
        Text("insights.chart.label.categoryRanking")
            .font(LKFont.label)
            .foregroundStyle(LKColor.textPrimary)
    }

    /// 沒有類別資料時的提示
    var emptyState: some View {
        Text("insights.chart.label.categoryData")
            .font(LKFont.footnote)
            .foregroundStyle(LKColor.textSecondary)
    }

    /// 依獲利排行逐列顯示的類別，每列都可點擊
    var rankRows: some View {
        VStack(alignment: .leading, spacing: LKSpacing.spacing4) {
            ForEach(Array(categories.enumerated()), id: \.element.name) { index, category in
                Button {
                    onCategoryTapped(category.name)
                } label: {
                    categoryRow(rank: index + 1, category: category, tint: tint(at: index))
                        .frame(minHeight: LKSize.tapMinIos)
                        .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityHint(
                    Text(
                        LocalizedStringResource(
                            "insights.chart.accessibility.viewOrders",
                            defaultValue: "\(category.name)"
                        )
                    )
                )
                .accessibilityValue(Text(verbatim: profitText(category.profit)))
                .accessibilityIdentifier(
                    BLAccessibilityID.Insights.categoryRankRow(category: category.name)
                )
            }
        }
    }

    /// 組出類別排行單列，依序為名次、類別名稱、獲利金額與相對於第一名的進度條
    ///
    /// - Parameters:
    ///   - rank: 名次，由 1 起算
    ///   - category: 類別資料
    ///   - tint: 進度條顏色
    /// - Returns: 類別列
    func categoryRow(rank: Int, category: InsightsCategory, tint: Color) -> some View {
        VStack(alignment: .leading, spacing: LKSpacing.spacing4) {
            categoryRowLayout {
                Text(verbatim: "\(rank). \(category.name)")
                    .font(LKFont.label)
                    .foregroundStyle(LKColor.textPrimary)

                if !dynamicTypeSize.isAccessibilitySize {
                    Spacer()
                }

                HStack(spacing: LKSpacing.spacing8) {
                    Text(verbatim: profitText(category.profit))
                        .blSingleLineAmount()
                        .font(LKFont.label)
                        .monospacedDigit()
                        .foregroundStyle(LKColor.textPrimary)

                    Image(systemName: "chevron.right")
                        .font(LKFont.footnote)
                        .foregroundStyle(LKColor.textSecondary)
                        .accessibilityHidden(true)
                }
                // 名稱太長時由名稱換行，金額維持原本的大小
                .layoutPriority(1)
            }

            // 進度條的顏色用來分辨類別，LeoKit 沒有分類色，沿用 App 色盤
            ProgressView(value: category.ratio)
                .progressViewStyle(BLProgressViewStyle(tint: tint, track: LKColor.bgInset))
        }
    }
}

// MARK: - Private Method

private extension InsightsCategoryCard {

    /// 進度條依排行順序循環使用的色彩序列
    var categoryTints: [Color] {
        [
            .blAccent,
            .blPurple,
            .blOrange,
            .blTeal,
            .blPink,
        ]
    }

    /// 類別列的排列版面，標準字級橫排，無障礙字級時金額與箭頭另起一列
    var categoryRowLayout: AnyLayout {
        dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: LKSpacing.spacing0))
            : AnyLayout(HStackLayout(spacing: LKSpacing.spacing8))
    }

    /// 獲利的顯示文字，讀不懂時為「—」
    ///
    /// - Parameter profit: 類別的獲利
    /// - Returns: 台幣金額或「—」
    func profitText(_ profit: Decimal?) -> String {
        OptionalPlaceholderFormatStyle(.twd(locale: locale)).format(profit)
    }

    /// 依排行順位取用循環色彩中的進度條顏色
    ///
    /// - Parameter index: 排行順位，由 0 起算
    /// - Returns: 該列進度條的顏色
    func tint(at index: Int) -> Color {
        categoryTints[index % categoryTints.count]
    }
}

// MARK: - Preview

#Preview("insights.chart.label.categoryRanking") {
    InsightsCategoryCard(categories: [
        InsightsCategory(name: "美妝保養", profit: 8_600, ratio: 1),
        InsightsCategory(name: "服飾配件", profit: 5_200, ratio: 0.6),
        InsightsCategory(name: "零食", profit: 1_900, ratio: 0.22),
    ]) { _ in
    }
    .padding()
}

#Preview("無分類資料") {
    InsightsCategoryCard(categories: []) { _ in
    }
    .padding()
}
