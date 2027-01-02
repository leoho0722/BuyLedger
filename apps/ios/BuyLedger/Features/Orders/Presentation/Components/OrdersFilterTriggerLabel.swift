//
//  OrdersFilterTriggerLabel.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import LeoKit
import SwiftUI

/// 整列寬的篩選觸發鈕內容：前導圖示、目前的條件與下拉箭頭，長文換行
struct OrdersFilterTriggerLabel: View {

    // MARK: - Properties

    /// 目前的動態字級；無障礙字級時省略前導圖示，把寬度留給文字
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// 前導的 SF Symbol 名稱
    let systemImage: String

    /// 目前條件的文字
    let title: LocalizedStringResource

    // MARK: - Body

    /// 圖示、文字與箭頭對齊第一行基線，外觀由套用的按鈕樣式決定
    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: LKSpacing.spacing8) {
            if !dynamicTypeSize.isAccessibilitySize {
                Image(systemName: systemImage)
                    .accessibilityHidden(true)
            }

            Text(title)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                .multilineTextAlignment(.leading)

            Image(systemName: "chevron.down")
                .accessibilityHidden(true)
        }
        .padding(.vertical, LKSpacing.spacing8)
    }
}

// MARK: - Preview

#Preview("整列寬的篩選觸發鈕") {
    VStack(spacing: LKSpacing.spacing12) {
        Button {
        } label: {
            OrdersFilterTriggerLabel(
                systemImage: "creditcard",
                title: "orders.list.label.selectPaymentMethod"
            )
        }
        .buttonStyle(.lk(.secondary, fullWidth: true))
    }
    .padding(LKSpacing.spacing16)
}
