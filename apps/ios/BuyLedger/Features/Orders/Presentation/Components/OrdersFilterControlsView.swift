//
//  OrdersFilterControlsView.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/10/30.
//

import BuyLedgerSharedPresentation
import LeoKit
import SwiftUI

/// Orders 窄版與寬版共用的狀態膠囊列與整合篩選按鈕
struct OrdersFilterControlsView: View {

    // MARK: - Properties

    /// 篩選摘要使用的顯示語系
    @Environment(\.locale) private var locale

    /// 訂單清單顯示的值
    let viewState: OrderListViewState

    /// 把使用者的操作交給訂單清單的共用 Store
    let send: @MainActor (_ intent: any SharedPresentation.orderlist.OrderListIntent) -> Void

    /// 是否顯示整合篩選按鈕
    let isUnifiedFilterTriggerShown: Bool

    /// 狀態膠囊列的水平內距
    let statusChipHorizontalInset: CGFloat

    /// 整合篩選按鈕的水平內距
    let unifiedFilterHorizontalInset: CGFloat

    // MARK: - Body

    /// 依呼叫端的尺寸與可見需求呈現狀態膠囊與整合篩選按鈕
    var body: some View {
        VStack(alignment: .leading, spacing: LKSpacing.spacing12) {
            statusChipStrip

            if isUnifiedFilterTriggerShown {
                unifiedFilterTrigger
            }
        }
    }
}

// MARK: - Private Views

private extension OrdersFilterControlsView {

    /// 可橫向捲動的訂單狀態篩選列
    var statusChipStrip: some View {
        ScrollView(.horizontal) {
            HStack(spacing: LKSpacing.spacing8) {
                ForEach(viewState.statusFilterOptions) {
                    statusChip($0)
                }
            }
            .padding(.horizontal, statusChipHorizontalInset)
        }
        .scrollIndicators(.hidden)
    }

    /// 顯示並切換單一訂單狀態篩選
    ///
    /// - Parameter filter: 要呈現的狀態篩選
    /// - Returns: 狀態篩選按鈕
    func statusChip(_ filter: OrderStatusFilter) -> some View {
        LKChip(
            AppLanguage.resolve(filter.title, locale: locale),
            isSelected: viewState.statusFilter == filter
        ) {
            send(
                OrderListIntent.StatusFilterSelected(status: filter.orderStatus?.sharedOrderStatus)
            )
        }
        .accessibilityIdentifier(BLAccessibilityID.Orders.statusChip(filter.id))
    }

    /// 顯示日期、類別與付款方式的整合篩選按鈕
    var unifiedFilterTrigger: some View {
        Button {
            send(OrderListIntent.FilterSheetTapped.shared)
        } label: {
            OrdersFilterTriggerLabel(
                systemImage: "line.3.horizontal.decrease",
                title: viewState.unifiedFilterTitle(language: AppLanguage(locale: locale))
            )
        }
        .buttonStyle(.lk(viewState.hasActiveFilters ? .tonal : .secondary, fullWidth: true))
        .padding(.horizontal, unifiedFilterHorizontalInset)
        .accessibilityAddTraits(viewState.hasActiveFilters ? .isSelected : [])
        .accessibilityIdentifier(BLAccessibilityID.Orders.filterButton)
    }
}

// MARK: - Nested Types

private extension OrdersFilterControlsView {

    /// 這個畫面送給共用 Store 的意圖
    typealias OrderListIntent = SharedPresentation.orderlist.OrderListIntent
}

// MARK: - Preview

#if DEBUG

#Preview("Orders 篩選控制") {
    OrdersFilterControlsView(
        viewState: .sample,
        send: { _ in },
        isUnifiedFilterTriggerShown: true,
        statusChipHorizontalInset: LKSpacing.spacing16,
        unifiedFilterHorizontalInset: LKSpacing.spacing16
    )
}

#endif
