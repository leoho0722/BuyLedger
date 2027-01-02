//
//  OrderFilterMenuLabel.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import LeoKit
import SwiftUI

/// 篩選表單選單列的內容：圖示、名稱、目前的值與指示箭頭，長文換行
struct OrderFilterMenuLabel<Value: View>: View {

    // MARK: - Properties

    /// 目前的動態字級，無障礙字級時目前的值移到名稱下方
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// 名稱前的 SF Symbol 名稱
    let systemImage: String

    /// 欄位名稱
    let title: LocalizedStringResource

    /// 目前的值
    @ViewBuilder let value: () -> Value

    // MARK: - Body

    /// 對齊第一行基線，一般字級左右並排，輔助使用的字級上下排列
    var body: some View {
        rowLayout {
            titleGroup

            if !dynamicTypeSize.isAccessibilitySize {
                Spacer(minLength: LKSpacing.spacing8)
            }

            valueGroup
        }
        .frame(maxWidth: .infinity, minHeight: LKSize.tapMinIos, alignment: .leading)
        .font(LKFont.body)
        .contentShape(Rectangle())
    }
}

// MARK: - Private Views

private extension OrderFilterMenuLabel {

    /// 圖示與欄位名稱
    var titleGroup: some View {
        HStack(alignment: .firstTextBaseline, spacing: LKSpacing.spacing8) {
            Image(systemName: systemImage)
                .foregroundStyle(LKColor.brand)
                .accessibilityHidden(true)

            Text(title)
                .fixedSize(horizontal: false, vertical: true)
                .foregroundStyle(LKColor.textPrimary)
        }
    }

    /// 目前的值與指示箭頭
    var valueGroup: some View {
        HStack(alignment: .firstTextBaseline, spacing: LKSpacing.spacing8) {
            value()
                .fixedSize(horizontal: false, vertical: true)
                .multilineTextAlignment(
                    dynamicTypeSize.isAccessibilitySize ? .leading : .trailing
                )
                .foregroundStyle(LKColor.textSecondary)

            Image(systemName: "chevron.up.chevron.down")
                .foregroundStyle(LKColor.brand)
                .accessibilityHidden(true)
        }
    }
}

// MARK: - Private Method

private extension OrderFilterMenuLabel {

    /// 名稱與值的排列
    var rowLayout: AnyLayout {
        dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: LKSpacing.spacing4))
            : AnyLayout(
                HStackLayout(alignment: .firstTextBaseline, spacing: LKSpacing.spacing8)
            )
    }
}

// MARK: - Preview

#Preview("篩選表單選單列") {
    List {
        OrderFilterMenuLabel(systemImage: "calendar", title: "orders.list.label.dateRange") {
            Text("orders.list.label.month")
        }
    }
}
