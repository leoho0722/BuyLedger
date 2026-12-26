//
//  OrdersRegularListContent.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/10/29.
//

import BuyLedgerSharedPresentation
import LeoKit
import SwiftUI

/// 寬版訂單清單欄的導覽列、搜尋與工具列
struct OrdersRegularListContent: View {

    // MARK: - Properties

    /// 清單的原生選取，由持有導覽的父層提供
    let selection: ListSelection

    /// 訂單清單共用 Store 的宿主，提供畫面的值與輸入元件的綁定
    let host: OrderListStoreFactory.Host

    /// 把使用者的操作交給訂單清單的共用 Store
    let send: @MainActor (_ intent: any SharedPresentation.orderlist.OrderListIntent) -> Void

    /// App 目前選用的顯示語系
    let language: AppLanguage

    // MARK: - Body

    /// 寬版清單欄與其搜尋及工具列
    var body: some View {
        OrdersRegularListColumn(
            selection: selection,
            host: host,
            send: send
        )
        .background(LKColor.bgCanvas)
        .task {
            send(OrderListIntent.ScreenAppeared.shared)
        }
        .blSearchable(
            text: searchText,
            prompt: Text("orders.list.placeholder.searchCustomersOrder")
        )
        .rootNavigationTitle("orders.list.title", language: language)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            OrdersToolbarContent(viewState: host.viewState, send: send)
        }
    }
}

// MARK: - Nested Types

private extension OrdersRegularListContent {

    /// 這個畫面送給共用 Store 的意圖
    typealias OrderListIntent = SharedPresentation.orderlist.OrderListIntent
}

// MARK: - Private Method

private extension OrdersRegularListContent {

    /// 搜尋文字的綁定
    var searchText: Binding<String> {
        host.binding(
            { $0.searchText },
            send: { OrderListIntent.SearchTextChanged(text: $0) }
        )
    }
}

// MARK: - Preview

#if DEBUG

#Preview("寬版訂單清單") {
    NavigationStack {
        OrdersRegularListContent(
            selection: ListSelection(read: { nil }, write: { _ in }),
            host: OrderListStoreFactory.Handle(fixed: .sample).host,
            send: { _ in },
            language: .traditionalChinese
        )
    }
    .environment(\.horizontalSizeClass, .regular)
    .environment(\.verticalSizeClass, .regular)
}

#endif
