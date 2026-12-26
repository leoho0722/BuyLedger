//
//  InsightsHeatmapCard.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/10/5.
//

import LeoKit
import SwiftUI

/// 分析頁的下單熱力圖卡，以過去 N 週的星期與週次格狀顯示每天的下單筆數
struct InsightsHeatmapCard: View {

    // MARK: - Properties

    /// 目前的動態字級，無障礙字級時週次欄固定寬度並可左右捲動
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// 熱力圖單一格子的高度，隨字級縮放 (以 `.caption2` 為基準)；可捲動時也作為欄寬
    @ScaledMetric(relativeTo: .caption2) private var heatmapCellHeight: CGFloat = 30

    /// 熱力圖左側星期欄寬，隨字級縮放 (以 `.caption` 為基準)
    @ScaledMetric(relativeTo: .caption) private var heatmapWeekdayColumnWidth: CGFloat = 28

    /// 熱力圖的格子資料，含每個週次與星期組合的下單筆數與單日最高筆數
    let heatmap: InsightsHeatmap

    /// 由週一起排列的 7 個星期縮寫，依 App 選定的語言呈現
    let weekdayLabels: [String]

    // MARK: - Body

    /// 卡片骨架，由上而下是標題與格狀熱力圖
    var body: some View {
        LKCard {
            VStack(alignment: .leading, spacing: LKSpacing.spacing12) {
                title

                heatmapGrid
            }
        }
    }
}

// MARK: - Private Views

private extension InsightsHeatmapCard {

    /// 卡片標題，點明涵蓋的週數
    var title: some View {
        Text(
            LocalizedStringResource(
                "insights.chart.label.heatmapPastWeeks",
                defaultValue: "\(weekCount)"
            )
        )
        .font(LKFont.label)
        .foregroundStyle(LKColor.textPrimary)
    }

    /// 格狀熱力圖，依字級切換版面，並附整圖的無障礙摘要
    var heatmapGrid: some View {
        gridLayout
            // 整圖摘要：讓使用者不必逐格走過就能理解這張圖的範圍與規模
            .accessibilityElement(children: .contain)
            .accessibilityLabel(
                Text(
                    LocalizedStringResource(
                        "insights.chart.accessibility.heatmapSummary",
                        defaultValue: "\(weekCount)\(maxCount)"
                    )
                )
            )
            .accessibilityIdentifier(BLAccessibilityID.Insights.heatmap)
    }

    /// 標準字級時各週平分卡片寬度，無障礙字級時改為可左右捲動
    @ViewBuilder
    var gridLayout: some View {
        if dynamicTypeSize.isAccessibilitySize {
            scrollableGrid
        } else {
            fittedGrid
        }
    }

    /// 塞滿卡片寬度的熱力圖：第一列為週次標籤，其後每個星期一列
    var fittedGrid: some View {
        LazyVGrid(columns: columns, spacing: LKSpacing.spacing4) {
            cornerSpacer
                .frame(width: heatmapWeekdayColumnWidth)

            weekLabels

            gridCells
        }
    }

    /// 星期欄固定在左側，各週為固定欄寬並可左右捲動，開啟時停在最近的週次
    var scrollableGrid: some View {
        HStack(alignment: .top, spacing: LKSpacing.spacing8) {
            VStack(alignment: .leading, spacing: LKSpacing.spacing4) {
                cornerSpacer

                ForEach(weekdayLabels.indices, id: \.self) {
                    weekdayColumnLabel($0)
                        .frame(height: heatmapCellHeight)
                }
            }

            ScrollView(.horizontal) {
                VStack(spacing: LKSpacing.spacing4) {
                    scrollableWeekLabels

                    ForEach(weekdayLabels.indices, id: \.self) {
                        scrollableRow(weekday: $0)
                    }
                }
            }
            .defaultScrollAnchor(.trailing, for: .initialOffset)
        }
    }

    /// 週次標籤列最左側的空格，高度與週次標籤相同
    var cornerSpacer: some View {
        Text(verbatim: " ")
            .font(LKFont.caption)
    }

    /// 塞滿版面的週次標籤列，W1 為最早的一週
    var weekLabels: some View {
        ForEach(0..<weekCount, id: \.self) {
            weekLabel($0)
                .frame(maxWidth: .infinity)
        }
    }

    /// 可捲動版面的週次標籤列
    var scrollableWeekLabels: some View {
        HStack(spacing: LKSpacing.spacing4) {
            ForEach(0..<weekCount, id: \.self) {
                weekLabel($0)
                    .frame(width: heatmapCellHeight)
            }
        }
    }

    /// 全部格子，依序排出每個星期的星期標籤與各週的熱力格
    var gridCells: some View {
        // 攤平成單層 `ForEach`，確保 `LazyVGrid` 正確建立 cell
        ForEach(0..<(7 * (weekCount + 1)), id: \.self) {
            cell(at: $0)
        }
    }

    /// 組出單一週次標籤
    ///
    /// - Parameter week: 由 0 起算的週次
    /// - Returns: 週次標籤
    func weekLabel(_ week: Int) -> some View {
        Text(verbatim: "W\(week + 1)")
            .font(LKFont.caption)
            .foregroundStyle(LKColor.textSecondary)
    }

    /// 組出可捲動版面中一個星期的各週熱力格
    ///
    /// - Parameter weekday: 0 為週一、6 為週日
    /// - Returns: 一列熱力格
    func scrollableRow(weekday: Int) -> some View {
        HStack(spacing: LKSpacing.spacing4) {
            ForEach(0..<weekCount, id: \.self) {
                heatmapCell(week: $0, weekday: weekday)
                    .frame(width: heatmapCellHeight)
            }
        }
    }

    /// 組出攤平後第 N 格的內容：每列第一格是星期標籤，其餘是熱力格
    ///
    /// - Parameter index: 攤平後的格子順位，由 0 起算
    /// - Returns: 星期標籤或熱力格
    @ViewBuilder
    func cell(at index: Int) -> some View {
        let weekday = index / (weekCount + 1)
        let column = index % (weekCount + 1)

        if column == 0 {
            weekdayColumnLabel(weekday)
                .frame(width: heatmapWeekdayColumnWidth, alignment: .leading)
        } else {
            heatmapCell(week: column - 1, weekday: weekday)
        }
    }

    /// 組出每列最左側的星期標籤
    ///
    /// - Parameter weekday: 0 為週一、6 為週日
    /// - Returns: 星期標籤
    func weekdayColumnLabel(_ weekday: Int) -> some View {
        Text(weekdayLabels[weekday])
            .font(LKFont.caption)
            .foregroundStyle(LKColor.textSecondary)
    }

    /// 組出熱力圖單一格子，顏色深淺依訂單筆數相對於最高筆數而定
    ///
    /// - Parameters:
    ///   - week: 由 0 起算的週次
    ///   - weekday: 0 為週一、6 為週日
    /// - Returns: 熱力格
    @ViewBuilder
    func heatmapCell(week: Int, weekday: Int) -> some View {
        let count = heatmap.cells[InsightsHeatmap.Key(week: week, weekday: weekday)] ?? 0
        let depth = BLHeatmapDepth.depth(for: count, maxCount: maxCount)

        // 明確設定高度撐起格子，因為形狀沒有 intrinsic size，
        // 在 `LazyVGrid` 中靠 `aspectRatio` 會被旁邊 `Text` 那列壓成 0 高度而完全不顯示
        LKShape.xs
            .frame(maxWidth: .infinity)
            .frame(height: heatmapCellHeight)
            .foregroundStyle(depth?.background ?? LKColor.bgSubtle)
            .overlay {
                if let depth {
                    Text(verbatim: "\(count)")
                        .font(LKFont.labelSm)
                        .foregroundStyle(depth.numeral)
                        .accessibilityHidden(true)
                }
            }
            // 排除零值格，避免朗讀沒有意義的數字，
            // 非零格子帶上「星期 + 第幾週」讓數字有座標可依附
            .accessibilityHidden(count == 0)
            .accessibilityLabel(
                Text(
                    LocalizedStringResource(
                        "insights.chart.accessibility.weekdayWeek",
                        defaultValue: "\(weekdayLabels[weekday])\(week + 1)"
                    )
                )
            )
            .accessibilityValue(
                Text(
                    LocalizedStringResource(
                        "insights.chart.accessibility.orderCount",
                        defaultValue: "\(count)"
                    )
                )
            )
    }
}

// MARK: - Private Method

private extension InsightsHeatmapCard {

    /// 熱力圖涵蓋的週數
    var weekCount: Int {
        InsightsHeatmap.weekCount
    }

    /// 格狀圖的欄配置：固定寬度的星期欄，加上每週一個等寬欄
    var columns: [GridItem] {
        [GridItem(.fixed(heatmapWeekdayColumnWidth), spacing: LKSpacing.spacing4)]
            + Array(
                repeating: GridItem(.flexible(), spacing: LKSpacing.spacing4),
                count: weekCount
            )
    }

    /// 整張熱力圖中最高的單日訂單筆數，沒有資料時為 1
    var maxCount: Int {
        heatmap.maxCount
    }
}

// MARK: - Preview

#Preview("下單熱力圖") {
    InsightsHeatmapCard(
        heatmap: InsightsHeatmap(
            cells: [
                InsightsHeatmap.Key(week: 7, weekday: 0): 3,
                InsightsHeatmap.Key(week: 7, weekday: 2): 1,
                InsightsHeatmap.Key(week: 6, weekday: 4): 2,
                InsightsHeatmap.Key(week: 4, weekday: 5): 5,
            ],
            maxCount: 5
        ),
        weekdayLabels: ["一", "二", "三", "四", "五", "六", "日"]
    )
    .padding()
}
