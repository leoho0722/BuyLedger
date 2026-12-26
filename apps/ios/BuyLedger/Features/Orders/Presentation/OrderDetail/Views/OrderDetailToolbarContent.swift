//
//  OrderDetailToolbarContent.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/10/20.
//

import BuyLedgerSharedPresentation
import SwiftUI

/// 訂單詳情的狀態與更多操作工具列
struct OrderDetailToolbarContent: ToolbarContent {

    // MARK: - Properties

    /// 決定操作選項的訂單內容
    let content: OrderDetailContent

    /// 是否正在變更狀態或刪除
    let isSaving: Bool

    /// 把使用者的操作交給訂單詳情的共用 Store
    let send: @MainActor (
        _ intent: any SharedPresentation.orderdetail.OrderDetailIntent
    ) -> Void

    // MARK: - Body

    /// 顯示狀態更新與更多操作選單
    var body: some ToolbarContent {
        ToolbarItem(placement: .primaryAction) {
            OrderDetailMenu(kind: .status, content: content, isSaving: isSaving, send: send)
        }

        ToolbarItem(placement: .primaryAction) {
            OrderDetailMenu(kind: .more, content: content, isSaving: isSaving, send: send)
        }
    }
}

// MARK: - Preview

#if DEBUG

#Preview("訂單詳情工具列") {
    NavigationStack {
        Color.clear
            .toolbar {
                OrderDetailToolbarContent(content: .sample, isSaving: false, send: { _ in })
            }
    }
}

#endif
