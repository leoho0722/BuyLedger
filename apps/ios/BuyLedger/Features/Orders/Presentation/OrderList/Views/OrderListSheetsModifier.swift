//
//  OrderListSheetsModifier.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedPresentation
import SwiftUI

/// 呈現訂單清單的篩選面板與類別選擇器，是否呈現由共用 Store 決定
private struct OrderListSheetsModifier: ViewModifier {

    // MARK: - Properties

    /// 訂單清單共用 Store 的宿主
    let host: OrderListStoreFactory.Host

    /// 把使用者的操作交給訂單清單的共用 Store
    let send: @MainActor (_ intent: any SharedPresentation.orderlist.OrderListIntent) -> Void

    /// 面板或選擇器的關閉動畫結束後執行的動作
    let onDismiss: () -> Void

    // MARK: - Body

    /// 在內容上掛載篩選面板與類別選擇器
    ///
    /// - Parameter content: 要套用的內容
    /// - Returns: 可以呈現兩個 sheet 的內容
    func body(content: Content) -> some View {
        content
            .sheet(item: filterSheet, onDismiss: onDismiss) {
                OrderFilterSheet(host: host, presentedSheet: $0, send: send)
            }
            .sheet(item: categoryPicker, onDismiss: onDismiss) {
                OrderCategoryPickerSheet(host: host, presentedPicker: $0, send: send)
            }
    }
}

// MARK: - Nested Types

private extension OrderListSheetsModifier {

    /// 兩個 sheet 送給共用 Store 的意圖
    typealias OrderListIntent = SharedPresentation.orderlist.OrderListIntent
}

// MARK: - Private Method

private extension OrderListSheetsModifier {

    /// 篩選面板的呈現綁定；Store 還開著面板時才是使用者往下滑關閉
    var filterSheet: Binding<OrderFilterSheetContent?> {
        Binding {
            host.viewState.filterSheet
        } set: { newValue in
            guard newValue == nil, host.viewState.filterSheet != nil else {
                return
            }
            send(OrderListIntent.SheetDismissed.shared)
        }
    }

    /// 類別選擇器的呈現綁定；Store 還開著選擇器時才是使用者往下滑關閉
    var categoryPicker: Binding<OrderCategoryPickerContent?> {
        Binding {
            host.viewState.categoryPicker
        } set: { newValue in
            guard newValue == nil, host.viewState.categoryPicker != nil else {
                return
            }
            send(OrderListIntent.PickerDismissed.shared)
        }
    }
}

// MARK: - View Extension

extension View {

    /// 掛載訂單清單的篩選面板與類別選擇器
    ///
    /// 掛在窄版與寬版共用的分欄層；掛在其中一種版面時，視窗改變大小會讓開啟中的面板關閉
    ///
    /// - Parameters:
    ///   - host: 訂單清單共用 Store 的宿主
    ///   - send: 把使用者的操作交給訂單清單的共用 Store
    ///   - onDismiss: 面板或選擇器的關閉動畫結束後執行的動作
    /// - Returns: 可以呈現兩個 sheet 的內容
    func orderListSheets(
        host: OrderListStoreFactory.Host,
        send: @escaping @MainActor (
            _ intent: any SharedPresentation.orderlist.OrderListIntent
        ) -> Void,
        onDismiss: @escaping () -> Void = {}
    ) -> some View {
        modifier(OrderListSheetsModifier(host: host, send: send, onDismiss: onDismiss))
    }
}
