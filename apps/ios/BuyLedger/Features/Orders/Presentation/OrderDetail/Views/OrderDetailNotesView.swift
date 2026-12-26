//
//  OrderDetailNotesView.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/10/9.
//

import LeoKit
import SwiftUI

/// 詳情中唯讀的備註卡片
struct OrderDetailNotesView: View {

    // MARK: - Properties

    /// 備註原文
    let notes: String

    // MARK: - Body

    /// 呈現備註標題與內文，並允許選取內文文字
    var body: some View {
        notesSection
    }
}

// MARK: - Private Views

private extension OrderDetailNotesView {

    /// 顯示唯讀備註卡片，由父層判斷有備註時呈現
    @ViewBuilder
    var notesSection: some View {
        VStack(alignment: .leading, spacing: LKSpacing.spacing8) {
            Text("orders.detail.label.notes")
                .font(LKFont.headline)
                .foregroundStyle(LKColor.textPrimary)

            LKCard {
                Text(notes)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .font(LKFont.subhead)
                    .foregroundStyle(LKColor.textPrimary)
                    .textSelection(.enabled)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// MARK: - Preview

#Preview("訂單詳情區段") {
    OrderDetailNotesView(notes: "客戶指定到貨後先拍照確認，再安排出貨。")
}
