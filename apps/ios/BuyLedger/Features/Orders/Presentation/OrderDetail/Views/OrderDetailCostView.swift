//
//  OrderDetailCostView.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/10/9.
//

import LeoKit
import SwiftUI

/// 將成本拆解呈現為圈狀圖與圖例
struct OrderDetailCostView: View {

    // MARK: - Properties

    /// 目前的動態字級，無障礙字級時圖例名稱與金額上下排列
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// App 目前選用的語系
    @Environment(\.locale) private var locale

    /// 成本項目旁裝飾色點的尺寸，隨字級縮放
    @ScaledMetric(relativeTo: .footnote)
    private var indicatorSize: CGFloat = LKSpacing.spacing8

    /// 總成本與各成本項目
    let breakdown: OrderDetailCostBreakdown

    // MARK: - Body

    /// 訂單的成本拆解區段
    var body: some View {
        costBreakdown
    }
}

// MARK: - Private Views

private extension OrderDetailCostView {

    /// 區段標題，以及包在卡片內的圈狀圖與逐項圖例
    var costBreakdown: some View {
        VStack(alignment: .leading, spacing: LKSpacing.spacing8) {
            Text("orders.detail.label.costBreakdown")
                .font(LKFont.headline)
                .foregroundStyle(LKColor.textPrimary)

            LKCard {
                VStack(alignment: .leading, spacing: LKSpacing.spacing16) {
                    BLDonutChart(
                        centerTitle: "orders.detail.label.totalCost",
                        centerValue: twdText(breakdown.totalCost),
                        segments: donutSegments
                    )
                    .frame(maxWidth: .infinity)

                    VStack(alignment: .leading, spacing: LKSpacing.spacing12) {
                        ForEach(breakdown.components) {
                            legendRow($0)
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// 顯示成本項目的色點、名稱與金額
    ///
    /// - Parameter component: 要顯示的成本項目
    /// - Returns: 合併為單一朗讀單位的圖例列
    func legendRow(_ component: OrderDetailCostComponent) -> some View {
        legendLayout {
            HStack(spacing: LKSpacing.spacing8) {
                LKShape.xs
                    .frame(width: indicatorSize, height: indicatorSize)
                    .foregroundStyle(costColor(for: component.tone))
                    .accessibilityHidden(true)

                Text(verbatim: component.title(locale: locale))
                    .font(LKFont.footnote)
                    .foregroundStyle(LKColor.textSecondary)
            }

            Spacer()

            Text(twdText(component.amount))
                .font(LKFont.footnote.weight(.semibold))
                .foregroundStyle(LKColor.textPrimary)
                .monospacedDigit()
                .blSingleLineAmount()
        }
        .fixedSize(horizontal: false, vertical: dynamicTypeSize.isAccessibilitySize)
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Private Method

private extension OrderDetailCostView {

    /// 圈狀圖的區段，由成本項目依語意色調換算為畫面色盤顏色；金額讀不懂的項目不占比例
    var donutSegments: [BLDonutSegment] {
        breakdown.components.map {
            BLDonutSegment(
                id: $0.id,
                label: $0.title(locale: locale),
                value: NSDecimalNumber(decimal: $0.amount ?? 0).doubleValue,
                color: costColor(for: $0.tone),
                valueDescription: twdText($0.amount)
            )
        }
    }

    /// 圖例列的排列版面，標準字級橫排，無障礙字級時上下排列
    var legendLayout: AnyLayout {
        dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: LKSpacing.spacing0))
            : AnyLayout(HStackLayout(spacing: LKSpacing.spacing8))
    }

    /// 新台幣金額文字；數值讀不懂時顯示「—」
    ///
    /// - Parameter amount: 金額
    /// - Returns: 依 App 語系格式化的文字
    func twdText(_ amount: Decimal?) -> String {
        amount.formatted(.optionalPlaceholder(.twd(locale: locale)))
    }

    /// 取得成本語意色調對應的色盤顏色
    ///
    /// - Parameter tone: 成本項目的語意色調
    /// - Returns: 該色調在色盤中的顏色
    func costColor(for tone: OrderDetailCostComponent.Tone) -> Color {
        switch tone {
        case .accent:
            return .blAccent

        case .orange:
            return .blOrange

        case .teal:
            return .blTeal

        case .purple:
            return .blPurple

        case .indigo:
            return .blIndigo

        case .pink:
            return .blPink

        case .yellow:
            return .blYellow
        }
    }
}

// MARK: - Preview

#if DEBUG

#Preview("訂單詳情區段") {
    if let breakdown = OrderDetailContent.sample.costBreakdown {
        OrderDetailCostView(breakdown: breakdown)
    }
}

#endif
