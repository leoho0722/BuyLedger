//
//  OrdersCompactView.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/5/1.
//

import BuyLedgerSharedPresentation
import SwiftUI

/// 窄版訂單瀏覽的清單內容，導覽由外層的分欄宿主持有
struct OrdersCompactView: View {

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

    /// 訂單清單與搜尋、工具列
    var body: some View {
        OrdersCompactListView(
            selection: selection,
            viewState: host.viewState,
            send: send
        )
        .task {
            send(OrderListIntent.ScreenAppeared.shared)
        }
        .blSearchable(
            text: searchText,
            prompt: Text("orders.list.placeholder.searchCustomersOrder")
        )
        .rootNavigationTitle(host.viewState.navigationTitle, language: language)
        .navigationBarTitleDisplayMode(.large)
        .toolbar {
            OrdersToolbarContent(viewState: host.viewState, send: send)
        }
    }
}

// MARK: - Nested Types

private extension OrdersCompactView {

    /// 這個畫面送給共用 Store 的意圖
    typealias OrderListIntent = SharedPresentation.orderlist.OrderListIntent
}

// MARK: - Private Method

private extension OrdersCompactView {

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

#Preview("iPhone 訂單瀏覽") {
    NavigationStack {
        OrdersCompactView(
            selection: ListSelection(read: { nil }, write: { _ in }),
            host: OrderListStoreFactory.Handle(fixed: .sample).host,
            send: { _ in },
            language: .traditionalChinese
        )
    }
}

#endif
