//
//  OrderDetailCostView.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/10/9.
//

import ComposableArchitecture
import SwiftUI

/// 將詳情 State 的成本項目呈現為圈狀圖與圖例
struct OrderDetailCostView: View {

    // MARK: - Properties

    /// 目前的動態字級，無障礙字級時圖例名稱與金額上下排列
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// App 目前選用的語系
    @Environment(\.locale) private var locale

    /// 裝飾色點的圓角，隨字級縮放
    @ScaledMetric(relativeTo: .footnote) private var indicatorRadius: CGFloat = 2

    /// 成本項目旁裝飾色點的尺寸，隨字級縮放
    @ScaledMetric(relativeTo: .footnote) private var indicatorSize: CGFloat = 8

    /// 詳情 State 計算的成本項目
    let components: [OrderDetailFeature.State.CostComponent]

    /// 目前詳情顯示的訂單
    let order: LedgerOrder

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
        VStack(alignment: .leading, spacing: BLSpacing.small) {
            Text("orders.detail.label.costBreakdown")
                .blTextStyle(.headline)

            BLCard {
                VStack(alignment: .leading, spacing: BLSpacing.large) {
                    BLDonutChart(
                        centerTitle: "orders.detail.label.totalCost",
                        centerValue: order.summary.totalCost.formatted(.twd(locale: locale)),
                        segments: donutSegments
                    )
                    .frame(maxWidth: .infinity)

                    VStack(alignment: .leading, spacing: BLSpacing.medium) {
                        ForEach(components) {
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
    /// - Parameter component: 詳情狀態提供的成本項目
    /// - Returns: 合併為單一朗讀單位的圖例列
    func legendRow(_ component: OrderDetailFeature.State.CostComponent) -> some View {
        legendLayout {
            HStack(spacing: BLSpacing.small) {
                RoundedRectangle(cornerRadius: indicatorRadius, style: .continuous)
                    .frame(width: indicatorSize, height: indicatorSize)
                    .foregroundStyle(costColor(for: component.tone))
                    .accessibilityHidden(true)

                legendTitle(component.title)
                    .blTextStyle(.footnote)
                    .foregroundStyle(.blSecondaryLabel)
            }

            Spacer()

            Text(component.value.formatted(.twd(locale: locale)))
                .font(BLTypographyStyle.footnote.font.weight(.semibold))
                .monospacedDigit()
        }
        .fixedSize(horizontal: false, vertical: dynamicTypeSize.isAccessibilitySize)
        .accessibilityElement(children: .combine)
    }

    /// 顯示成本項目的名稱，固定區塊依 App 語言翻譯，費用項目是使用者資料、原樣顯示
    ///
    /// - Parameter title: 成本項目的標題
    /// - Returns: 對應的名稱文字
    @ViewBuilder
    func legendTitle(_ title: OrderDetailFeature.State.CostComponent.Title) -> some View {
        switch title {
        case .catalog(let resource):
            Text(resource)

        case .verbatim(let name):
            Text(verbatim: name)
        }
    }
}

// MARK: - Private Method

private extension OrderDetailCostView {

    /// 圈狀圖的區段，由成本項目依語意色調換算為畫面色盤顏色，朗讀金額以系統樣式格式化
    var donutSegments: [BLDonutSegment] {
        components.map {
            BLDonutSegment(
                id: $0.id,
                label: titleText(for: $0.title),
                value: NSDecimalNumber(decimal: $0.value).doubleValue,
                color: costColor(for: $0.tone),
                valueDescription: $0.value.formatted(.twd(locale: locale))
            )
        }
    }

    /// 圖例列的排列版面，標準字級橫排，無障礙字級時上下排列
    var legendLayout: AnyLayout {
        dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 0))
            : AnyLayout(HStackLayout(spacing: BLSpacing.small))
    }

    /// 把成本項目的標題轉成朗讀與圈狀圖使用的文字，固定區塊依 App 語言解析，費用項目原樣使用
    ///
    /// - Parameter title: 成本項目的標題
    /// - Returns: 標題的顯示文字
    func titleText(for title: OrderDetailFeature.State.CostComponent.Title) -> String {
        switch title {
        case .catalog(let resource):
            AppLanguage.resolve(resource, locale: locale)

        case .verbatim(let name):
            name
        }
    }

    /// 取得成本語意色調對應的色盤顏色
    ///
    /// - Parameter tone: 成本項目的語意色調
    /// - Returns: 該色調在色盤中的顏色
    func costColor(for tone: OrderDetailFeature.State.CostComponent.Tone) -> Color {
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

#Preview("訂單詳情區段") {
    let detail = OrderDetailFeature.State(
        orderID: LedgerOrder.sampleOrders[0].id,
        orders: SharedReader(value: LedgerOrder.sampleOrders)
    )

    OrderDetailCostView(components: detail.costComponents, order: LedgerOrder.sampleOrders[0])
}
