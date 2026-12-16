//
//  InsightsCostStructureCard.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/10/5.
//

import SwiftUI

/// 分析頁的成本結構卡，以圈狀圖與圖例呈現各項成本占總成本的比例
struct InsightsCostStructureCard: View {

    // MARK: - Properties

    /// App 根層依語言偏好注入的 `locale`
    @Environment(\.locale) private var locale

    /// 成本結構的各個區塊，金額描述已由 `InsightsFeature.State` 格式化
    let slices: [InsightsFeature.State.CostSlice]

    /// 全期成本總和，顯示在圈狀圖中央
    let totalCost: Decimal

    // MARK: - Body

    /// 卡片骨架，由上而下是標題，其下為圈狀圖與圖例
    var body: some View {
        BLCard {
            VStack(alignment: .leading, spacing: BLSpacing.medium) {
                title

                breakdown
            }
        }
    }
}

// MARK: - Private Views

private extension InsightsCostStructureCard {

    /// 固定顯示「成本結構」的卡片標題
    var title: some View {
        Text("insights.chart.label.costStructure")
            .font(BLTypographyStyle.subhead.font.weight(.semibold))
            .foregroundStyle(.blLabel)
    }

    /// 圈狀圖與圖例上下排列
    var breakdown: some View {
        VStack(alignment: .leading, spacing: BLSpacing.large) {
            donut

            legend
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// 成本結構圈狀圖，中央顯示總成本，圖表標題由元件依環境 `locale` 解析預設文字
    var donut: some View {
        BLDonutChart(
            centerTitle: "orders.detail.label.totalCost",
            centerValue: totalCost.formatted(.twd(locale: locale)),
            segments: donutSegments
        )
        .frame(maxWidth: .infinity)
        .accessibilityIdentifier(BLAccessibilityID.Insights.costDonut)
    }

    /// 圖例，每個成本區塊一列
    var legend: some View {
        VStack(alignment: .leading, spacing: BLSpacing.small) {
            ForEach(slices) {
                legendRow($0)
            }
        }
    }

    /// 組出圖例單列，依序為色塊、區塊名稱與金額
    ///
    /// - Parameter slice: 成本區塊
    /// - Returns: 圖例列
    func legendRow(_ slice: InsightsFeature.State.CostSlice) -> some View {
        HStack(spacing: BLSpacing.small) {
            RoundedRectangle(cornerRadius: 2, style: .continuous)
                .frame(width: 8, height: 8)
                .foregroundStyle(color(for: slice.tone))
                .accessibilityHidden(true)

            legendTitle(slice.title)
                .blTextStyle(.caption)
                .foregroundStyle(.blSecondaryLabel)

            Spacer()

            Text(verbatim: slice.valueDescription)
                .font(BLTypographyStyle.caption.font.weight(.semibold))
                .monospacedDigit()
                .foregroundStyle(.blLabel)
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

    /// 圈狀圖的區段：標籤依環境 `locale` 解析，色彩依語意色調套用
    var donutSegments: [BLDonutSegment] {
        slices.map {
            BLDonutSegment(
                id: $0.id,
                label: titleText(for: $0.title),
                value: $0.value,
                color: color(for: $0.tone),
                valueDescription: $0.valueDescription
            )
        }
    }

    /// 把區段標題轉成圈狀圖與朗讀使用的文字，固定區塊依 App 語言解析，費用項目原樣使用
    ///
    /// - Parameter title: 區段的標題
    /// - Returns: 標題的顯示文字
    func titleText(for title: InsightsCostSegment.Title) -> String {
        switch title {
        case .catalog(let resource):
            AppLanguage.resolve(resource, locale: locale)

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
        slices: InsightsFeature.State().costDonutSlices(
            segments,
            locale: AppLanguage.traditionalChinese.locale
        ),
        totalCost: 14_400
    )
    .padding()
}
