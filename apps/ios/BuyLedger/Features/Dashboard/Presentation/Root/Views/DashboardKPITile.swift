//
//  DashboardKPITile.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/10/5.
//

import LeoKit
import SwiftUI

/// 總覽的單一 KPI 卡片，由上而下是 `tint` 色點與標籤、大數字、變化指標
struct DashboardKPITile: View {

    // MARK: - Properties

    /// 指標下方的變化說明，例如 `+18.2% MoM` (已格式化，原樣顯示)；沒有上月比較值時為 `— MoM`
    let delta: String

    /// 指標的穩定識別值
    let kpi: BLAccessibilityID.Dashboard.KPI

    /// 卡片左上方的指標名稱，例如「營業額」、「毛利率」
    let label: LocalizedStringResource

    /// 左上方色點顏色，用來區分指標分類
    let tint: Color

    /// 變化指標相對上月的走向，決定變化率文字的顏色
    let trend: BLTrend

    /// 卡片中央顯示的數值字串 (已預先 format)
    let value: String

    // MARK: - Body

    /// 卡片骨架，合併成單一朗讀單位並以 identifier 供測試定位
    var body: some View {
        LKCard {
            VStack(alignment: .leading, spacing: LKSpacing.spacing4) {
                header

                valueText

                deltaText
            }
        }
        // 保留合併朗讀，數值由 `accessibilityValue` 提供
        // 合併後子元素查不到，測試以卡片 identifier 定位後讀該元素的 value
        .accessibilityElement(children: .combine)
        .accessibilityValue(Text(value))
        .accessibilityIdentifier(BLAccessibilityID.Dashboard.kpiTile(kpi))
    }
}

// MARK: - Private Views

private extension DashboardKPITile {

    /// 左上方的 `tint` 色點與指標名稱
    var header: some View {
        HStack(spacing: LKSpacing.spacing8) {
            // 純裝飾色點，語意已由標籤文字承載
            Circle()
                .frame(width: LKSpacing.spacing8, height: LKSpacing.spacing8)
                .foregroundStyle(tint)
                .accessibilityHidden(true)

            Text(label)
                .font(LKFont.footnote.weight(.medium))
                .foregroundStyle(LKColor.textSecondary)
        }
    }

    /// 中段的大數字，維持單行，放不下時才縮小，數字不會從中間換行
    var valueText: some View {
        Text(value)
            .blSingleLineAmount()
            .font(LKFont.title3.weight(.bold))
            .monospacedDigit()
            .foregroundStyle(LKColor.textPrimary)
    }

    /// 下方的變化指標，依走向著色
    var deltaText: some View {
        Text(verbatim: delta)
            .font(LKFont.caption.weight(.medium))
            .foregroundStyle(deltaColor)
    }
}

// MARK: - Private Method

private extension DashboardKPITile {

    /// 變化率文字的顏色，上升為綠、下降為紅，沒有上月資料可比時為次要文字色
    var deltaColor: Color {
        switch trend {
        case .up:
            return LKColor.successInk

        case .down:
            return LKColor.dangerInk

        case .unavailable:
            return LKColor.textSecondary
        }
    }
}

// MARK: - Preview

#Preview("KPI 卡") {
    let delta = "+18.2% MoM"

    DashboardKPITile(
        delta: delta,
        kpi: .revenue,
        label: "dashboard.overview.label.revenue",
        tint: LKColor.brand,
        trend: .up,
        value: "$53,780"
    )
    .padding()
}
