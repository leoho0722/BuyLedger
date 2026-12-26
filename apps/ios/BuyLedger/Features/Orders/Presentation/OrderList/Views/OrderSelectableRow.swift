//
//  OrderSelectableRow.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/7/31.
//

import LeoKit
import SwiftUI

/// 訂單清單多選模式下的可勾選列，供 compact 與 regular 版面共用
struct OrderSelectableRow: View {

    // MARK: - Properties

    /// 要呈現的訂單
    let item: OrderListItem

    /// 是否已勾選
    let isSelected: Bool

    /// 是否顯示訂購日期
    var isShowingDate: Bool = true

    /// 使用者點擊列時執行的動作
    let onToggle: () -> Void

    // MARK: - Body

    /// 可勾選的訂單列內容
    var body: some View {
        Button {
            onToggle()
        } label: {
            rowContent
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

// MARK: - Private Views

private extension OrderSelectableRow {

    /// 顯示目前的勾選狀態，朗讀由整列的選取特徵表達
    var selectionIndicator: some View {
        Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
            // 圖示維持一般字重，覆寫標題樣式預設的半粗體
            .font(LKFont.title3.weight(.regular))
            .foregroundStyle(isSelected ? LKColor.brand : LKColor.borderControl)
            .accessibilityHidden(true)
    }

    /// 顯示勾選圖示與訂單摘要，整列皆可點擊
    var rowContent: some View {
        HStack(spacing: LKSpacing.spacing12) {
            selectionIndicator

            OrderRowView(content: item.content, isShowingDate: isShowingDate)
                .accessibilityIdentifier(BLAccessibilityID.Orders.row(orderID: item.id))
        }
        .padding(.horizontal, LKSpacing.spacing16)
        .padding(.vertical, LKSpacing.spacing4)
        .contentShape(Rectangle())
    }
}

// MARK: - Preview

#if DEBUG

#Preview("可勾選訂單列") {
    List {
        OrderSelectableRow(
            item: OrderListItem(sample: LedgerOrder.sampleOrders[0]),
            isSelected: true
        ) {
        }

        OrderSelectableRow(
            item: OrderListItem(sample: LedgerOrder.sampleOrders[1]),
            isSelected: false
        ) {
        }
    }
}

#endif
