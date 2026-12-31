//
//  InsightsCostStructureCard.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/10/5.
//

import LeoKit
import SwiftUI

/// 分析頁的成本結構卡，以圈狀圖與圖例呈現各項成本占總成本的比例
struct InsightsCostStructureCard: View {

    // MARK: - Properties

    /// 目前的動態字級，無障礙字級時圖例的名稱與金額上下排列
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// App 根層依語言偏好注入的 `locale`
    @Environment(\.locale) private var locale

    /// 圖例圓點的直徑，隨字級縮放 (以 `.caption` 為基準)
    @ScaledMetric(relativeTo: .caption) private var legendSwatchSize: CGFloat = LKSpacing.spacing8

    /// 成本結構的各個項目，金額描述已格式化
    let slices: [InsightsCostSlice]

    /// 全期成本總和，顯示在圈狀圖中央；讀不懂時為 `nil`，顯示「—」
    let totalCost: Decimal?

    // MARK: - Body

    /// 卡片骨架，由上而下是標題，其下為圈狀圖與圖例，沒有任何成本時改顯示提示
    var body: some View {
        LKCard {
            VStack(alignment: .leading, spacing: LKSpacing.spacing12) {
                title

                if slices.isEmpty {
                    emptyState
                } else {
                    breakdown
                }
            }
        }
    }
}

// MARK: - Private Views

private extension InsightsCostStructureCard {

    /// 固定顯示「成本結構」的卡片標題
    var title: some View {
        Text("insights.chart.label.costStructure")
            .font(LKFont.label)
            .foregroundStyle(LKColor.textPrimary)
    }

    /// 沒有任何成本時的提示
    var emptyState: some View {
        Text("insights.chart.label.noCostData")
            .font(LKFont.footnote)
            .foregroundStyle(LKColor.textSecondary)
    }

    /// 圈狀圖與圖例上下排列
    var breakdown: some View {
        VStack(alignment: .leading, spacing: LKSpacing.spacing16) {
            donut

            legend
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// 成本結構圈狀圖，中央顯示總成本，圖表標題由元件依環境 `locale` 解析預設文字
    var donut: some View {
        BLDonutChart(
            centerTitle: "orders.detail.label.totalCost",
            centerValue: OptionalPlaceholderFormatStyle(.twd(locale: locale)).format(totalCost),
            segments: donutSegments
        )
        .frame(maxWidth: .infinity)
        .accessibilityIdentifier(BLAccessibilityID.Insights.costDonut)
    }

    /// 圖例，每個成本區塊一列
    var legend: some View {
        VStack(alignment: .leading, spacing: LKSpacing.spacing8) {
            ForEach(slices) {
                legendRow($0)
            }
        }
    }

    /// 組出圖例單列，依序為圓點、區塊名稱與金額；無障礙字級時金額排到名稱下方
    ///
    /// - Parameter slice: 成本區塊
    /// - Returns: 圖例列
    func legendRow(_ slice: InsightsCostSlice) -> some View {
        HStack(spacing: LKSpacing.spacing8) {
            Circle()
                .frame(width: legendSwatchSize, height: legendSwatchSize)
                .foregroundStyle(color(for: slice.tone))
                .accessibilityHidden(true)

            legendDetailLayout {
                legendTitle(slice.title)
                    .font(LKFont.caption)
                    .foregroundStyle(LKColor.textSecondary)

                if !dynamicTypeSize.isAccessibilitySize {
                    Spacer()
                }

                // 名稱太長時由名稱換行，金額維持原本的大小
                Text(verbatim: slice.valueDescription)
                    .blSingleLineAmount()
                    .font(LKFont.labelSm)
                    .monospacedDigit()
                    .foregroundStyle(LKColor.textPrimary)
                    .layoutPriority(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .accessibilityElement(children: .combine)
    }

    /// 顯示圖例的標題，固定區塊依 App 語言翻譯，費用項目是使用者資料、原樣顯示
    ///
    /// - Parameter title: 區段的標題
    /// - Returns: 對應的文字
    @ViewBuilder
    func legendTitle(_ title: InsightsCostSegment.Title) -> some View {
        switch title {
        case .catalog(let resource):
            Text(resource)

        case .verbatim(let name):
            Text(verbatim: name)
        }
    }
}

// MARK: - Private Method

private extension InsightsCostStructureCard {

    /// 圖例名稱與金額的排列版面，標準字級橫排，無障礙字級時金額另起一列
    var legendDetailLayout: AnyLayout {
        dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: LKSpacing.spacing0))
            : AnyLayout(HStackLayout(spacing: LKSpacing.spacing8))
    }

    /// 圈狀圖的區段：標籤依環境 `locale` 解析，色彩依語意色調套用
    ///
    /// - Note: 金額讀不懂的項目算不出占比，只在圖例以「—」列出
    var donutSegments: [BLDonutSegment] {
        slices.compactMap { slice in
            slice.value.map {
                BLDonutSegment(
                    id: slice.id,
                    label: titleText(for: slice.title),
                    value: $0,
                    color: color(for: slice.tone),
                    valueDescription: slice.valueDescription
                )
            }
        }
    }

    /// 把區段標題轉成圈狀圖與朗讀使用的文字，固定區塊依 App 語言解析，費用項目原樣使用
    ///
    /// - Parameter title: 區段的標題
    /// - Returns: 標題的顯示文字
    func titleText(for title: InsightsCostSegment.Title) -> String {
        switch title {
        case .catalog(let resource):
            AppLanguage(locale: locale).resolve(resource)

        case .verbatim(let name):
            name
        }
    }

    /// 依語意色調取得圈狀圖與圖例使用的色彩
    ///
    /// - Parameter tone: 成本區塊的語意色調
    /// - Returns: 對應的色彩
    func color(for tone: InsightsCostSegment.Tone) -> Color {
        switch tone {
        case .accent:
            .blAccent

        case .teal:
            .blTeal

        case .purple:
            .blPurple

        case .indigo:
            .blIndigo

        case .orange:
            .blOrange

        case .pink:
            .blPink

        case .yellow:
            .blYellow
        }
    }
}

// MARK: - Preview

#Preview("insights.chart.label.costStructure") {
    let segments = [
        InsightsCostSegment(
            kind: .itemCost,
            title: .catalog("orders.detail.label.itemCost"),
            value: 12_000,
            tone: .accent
        ),
        InsightsCostSegment(
            kind: .domesticShipping,
            title: .catalog("orders.detail.label.localShipping"),
            value: 1_500,
            tone: .teal
        ),
        InsightsCostSegment(
            kind: .fee(name: "包材費"),
            title: .verbatim("包材費"),
            value: 900,
            tone: .orange
        ),
    ]

    InsightsCostStructureCard(
        slices: segments.map {
            InsightsCostSlice($0, locale: AppLanguage.traditionalChinese.locale)
        },
        totalCost: 14_400
    )
    .padding()
}

#Preview("沒有成本") {
    InsightsCostStructureCard(slices: [], totalCost: 0)
        .padding()
}
