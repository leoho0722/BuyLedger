//
//  OrderEditSelectionRow.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/10/8.
//

import LeoKit
import SwiftUI

/// 保留系統按壓高亮的訂單選擇列，無障礙字級時標題在上、目前值在下
struct OrderEditSelectionRow<Value: View>: View {

    // MARK: - Properties

    /// Dynamic Type 尺寸，無障礙字級時標題與目前值改為上下排列
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// 開啟對應選擇器的動作
    private let action: () -> Void

    /// UI 測試使用的原有識別碼
    private let identifier: String

    /// 選擇列是否可以點擊
    private let isEnabled: Bool

    /// 列的本地化標題
    private let title: LocalizedStringKey

    /// 選取值或尚未選取的提示
    private let value: Value

    /// 一般字級時目前值折行後的對齊方式
    private let valueAlignment: TextAlignment

    // MARK: - Init

    /// 建立選擇列，保留呼叫端的選取值呈現與無障礙文字
    ///
    /// - Parameters:
    ///   - title: 列的本地化標題
    ///   - identifier: 原有的 UI 測試識別碼
    ///   - isEnabled: 選擇列是否可以點擊
    ///   - valueAlignment: 一般字級時目前值折行後的對齊方式
    ///   - action: 點擊列時執行的動作
    ///   - value: 選取值或提示文字
    init(
        title: LocalizedStringKey,
        identifier: String,
        isEnabled: Bool = true,
        valueAlignment: TextAlignment = .leading,
        action: @escaping () -> Void,
        @ViewBuilder value: () -> Value
    ) {
        self.title = title
        self.identifier = identifier
        self.isEnabled = isEnabled
        self.valueAlignment = valueAlignment
        self.action = action
        self.value = value()
    }

    // MARK: - Body

    /// 組合區段或元件的內容，停用時不可點擊
    var body: some View {
        Button(action: action) {
            rowLabel
        }
        .disabled(!isEnabled)
        .accessibilityIdentifier(identifier)
    }
}

// MARK: - Private Views

private extension OrderEditSelectionRow {

    /// 標題、目前值與裝飾性導覽箭頭，無障礙字級時上下排列
    var rowLabel: some View {
        layout {
            Text(title)
                .foregroundStyle(LKColor.textPrimary)

            if !dynamicTypeSize.isAccessibilitySize {
                Spacer(minLength: LKSpacing.spacing8)
            }

            valueLabel
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        // 系統按鈕會把標籤染成強調色，以文字色為基準
        .foregroundStyle(LKColor.textPrimary)
        .contentShape(Rectangle())
    }

    /// 目前值與裝飾性導覽箭頭
    var valueLabel: some View {
        HStack(spacing: LKSpacing.spacing8) {
            value
                .multilineTextAlignment(
                    dynamicTypeSize.isAccessibilitySize ? .leading : valueAlignment
                )
                .foregroundStyle(LKColor.textSecondary)

            Image(systemName: "chevron.right")
                .font(LKFont.labelSm)
                .foregroundStyle(LKColor.textSecondary)
                .accessibilityHidden(true)
        }
    }
}

// MARK: - Private Method

private extension OrderEditSelectionRow {

    /// 一般字級時標題與目前值橫排，無障礙字級時上下堆疊
    var layout: AnyLayout {
        dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: LKSpacing.spacing4))
            : AnyLayout(HStackLayout(spacing: LKSpacing.spacing8))
    }
}

// MARK: - Preview

#Preview {
    Form {
        OrderEditSelectionRow(
            title: "orders.detail.label.orderSource",
            identifier: BLAccessibilityID.OrderEdit.sourceRow,
            action: {
            }
        ) {
            Text("orders.edit.label.selectSource")
        }
    }
}
