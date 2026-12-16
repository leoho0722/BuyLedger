//
//  QuoteSelectionRow.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/16.
//

import SwiftUI

/// 報價試算的選擇列：左側是選項名稱，右側是目前選定的值與前進箭頭，點擊後開啟選擇器
struct QuoteSelectionRow<Value: View>: View {

    // MARK: - Properties

    /// Dynamic Type 尺寸，無障礙字級時名稱與目前值改為上下排列
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// 點擊選擇列時開啟選擇器的動作
    private let action: () -> Void

    /// UI 測試定位用的識別碼
    private let identifier: String

    /// 選擇列是否可以點擊
    private let isEnabled: Bool

    /// 選項名稱
    private let title: LocalizedStringResource

    /// 目前選定的值，或尚未選定時的提示
    private let value: Value

    // MARK: - Init

    /// 建立選擇列，目前值的呈現由呼叫端決定
    ///
    /// - Parameters:
    ///   - title: 選項名稱
    ///   - identifier: UI 測試定位用的識別碼
    ///   - isEnabled: 選擇列是否可以點擊
    ///   - action: 點擊選擇列時開啟選擇器的動作
    ///   - value: 目前選定的值，或尚未選定時的提示
    init(
        title: LocalizedStringResource,
        identifier: String,
        isEnabled: Bool = true,
        action: @escaping () -> Void,
        @ViewBuilder value: () -> Value
    ) {
        self.title = title
        self.identifier = identifier
        self.isEnabled = isEnabled
        self.action = action
        self.value = value()
    }

    // MARK: - Body

    /// 整列是一個按鈕，停用時不可點擊
    var body: some View {
        Button(action: action) {
            rowLabel
        }
        .buttonStyle(.plain)
        .disabled(!isEnabled)
        .accessibilityIdentifier(identifier)
    }
}

// MARK: - Private Views

private extension QuoteSelectionRow {

    /// 名稱、目前值與裝飾性前進箭頭，無障礙字級時名稱在上、目前值在下
    var rowLabel: some View {
        layout {
            Text(title)
                .fixedSize(horizontal: false, vertical: true)
                .font(BLTypographyStyle.subhead.font.weight(.semibold))
                .foregroundStyle(.blSecondaryLabel)

            Spacer(minLength: BLSpacing.small)

            valueLabel
        }
        .fixedSize(horizontal: false, vertical: dynamicTypeSize.isAccessibilitySize)
        // 上下排列時沒有 Spacer 撐開寬度，灰底要填滿整列
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, BLSpacing.small)
        .padding(.horizontal, BLSpacing.medium)
        .background(.blFillTertiary)
        .clipShape(RoundedRectangle(cornerRadius: BLRadius.small, style: .continuous))
        .contentShape(Rectangle())
    }

    /// 目前值與前進箭頭
    var valueLabel: some View {
        HStack(spacing: BLSpacing.small) {
            value
                .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 1)
                .font(BLTypographyStyle.subhead.font.weight(.semibold))
                .foregroundStyle(.blLabel)

            Image(systemName: "chevron.right")
                .font(BLTypographyStyle.caption.font.weight(.semibold))
                .foregroundStyle(.blTertiaryLabel)
                .accessibilityHidden(true)
        }
    }
}

// MARK: - Private Method

private extension QuoteSelectionRow {

    /// 一般字級時名稱與目前值橫排，無障礙字級時上下堆疊
    var layout: AnyLayout {
        dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: BLSpacing.extraSmall))
            : AnyLayout(HStackLayout(spacing: BLSpacing.small))
    }
}

// MARK: - Preview

#Preview("選擇列") {
    VStack(spacing: BLSpacing.medium) {
        QuoteSelectionRow(
            title: "orders.detail.label.orderSource",
            identifier: BLAccessibilityID.Quote.orderSourceRow,
            action: {
            }
        ) {
            Text(verbatim: "蝦皮")
        }

        QuoteSelectionRow(
            title: "orders.list.label.paymentMethod",
            identifier: BLAccessibilityID.Quote.paymentMethodRow,
            isEnabled: false,
            action: {
            }
        ) {
            Text("quote.calculator.label.selectOrderSourceFirst")
        }
    }
    .padding()
}
