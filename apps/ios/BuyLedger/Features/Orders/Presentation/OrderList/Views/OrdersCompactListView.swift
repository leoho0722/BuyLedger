//
//  OrdersCompactListView.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/10/9.
//

import BuyLedgerSharedPresentation
import LeoKit
import SwiftUI

/// 窄版訂單清單的篩選列、載入訊息與日期分組
struct OrdersCompactListView: View {

    // MARK: - Properties

    /// App 根層依語言偏好注入的 `locale`
    @Environment(\.locale) private var locale

    /// 分隔線的高度，列內距保留此高度給卡片內分隔線
    @Environment(\.pixelLength) private var pixelLength

    /// 清單的原生選取，由持有導覽的父層提供
    let selection: ListSelection

    /// 訂單清單顯示的值
    let viewState: OrderListViewState

    /// 把使用者的操作交給訂單清單的共用 Store
    let send: @MainActor (_ intent: any SharedPresentation.orderlist.OrderListIntent) -> Void

    // MARK: - Body

    /// 原生清單列承載選取；每筆訂單保留卡片外觀
    var body: some View {
        List(selection: listSelection) {
            controls

            orderSections
        }
        .contentMargins(
            .bottom,
            LKSpacing.spacing32 - BLCardRowMetrics.edgeRoom,
            for: .scrollContent
        )
        .listStyle(.plain)
        .environment(\.defaultMinListRowHeight, 0)
        .scrollContentBackground(.hidden)
        .background(LKColor.bgCanvas)
        .accessibilityIdentifier(BLAccessibilityID.Orders.listRoot)
        .scrollDismissesKeyboard(.interactively)
    }
}

// MARK: - Private Views

private extension OrdersCompactListView {

    /// 篩選列沿用原本的垂直間距
    var controls: some View {
        OrdersFilterControlsView(
            viewState: viewState,
            send: send,
            isUnifiedFilterTriggerShown: true,
            statusChipHorizontalInset: LKSpacing.spacing16,
            unifiedFilterHorizontalInset: LKSpacing.spacing16
        )
        .padding(.top, LKSpacing.spacing8)
        .padding(.bottom, LKSpacing.spacing12)
        .listRowInsets(EdgeInsets())
        .listRowSeparator(.hidden)
        .listRowBackground(Color.clear)
    }

    /// 依載入狀態顯示載入中、失敗訊息與重試鍵，或載入完成後的空狀態與依日期分組的訂單列
    @ViewBuilder
    var orderSections: some View {
        switch viewState.loadState {
        case .loading:
            ProgressView("orders.list.label.loadOrders")
                .frame(maxWidth: .infinity, alignment: .center)
                .padding(.top, LKSpacing.spacing16)
                .accessibilityIdentifier(BLAccessibilityID.Orders.listLoading)
                .listRowInsets(EdgeInsets())
                .listRowSeparator(.hidden)
                .listRowBackground(Color.clear)

        case .failed(let message):
            OrdersListLoadFailureRow(horizontalInset: LKSpacing.spacing16, message: message) {
                send(OrderListIntent.RetryRequested.shared)
            }
            .listRowInsets(EdgeInsets())
            .listRowSeparator(.hidden)
            .listRowBackground(Color.clear)

        case .loaded:
            loadedSections
        }
    }

    /// 載入完成後顯示空狀態或依日期分組的訂單列
    @ViewBuilder
    var loadedSections: some View {
        if viewState.sections.isEmpty {
            emptyState
        } else {
            ForEach(
                Array(viewState.sections.enumerated()),
                id: \.element.id
            ) { sectionIndex, section in
                dateHeader(section, index: sectionIndex)

                ForEach(Array(section.items.enumerated()), id: \.element.id) { index, item in
                    let position = BLCardRowPosition(index: index, count: section.items.count)

                    if viewState.isSelecting {
                        selectableRow(item: item, position: position)
                    } else {
                        navigableRow(item: item, position: position)
                    }
                }
            }
        }
    }

    /// 沒有符合條件的訂單時顯示的空狀態
    var emptyState: some View {
        LKEmptyState(
            AppLanguage.resolve("orders.list.label.matchingOrders", locale: locale),
            systemImage: "tray",
            message: AppLanguage.resolve("orders.list.message.tryChangingSearch", locale: locale)
        )
        .frame(maxWidth: .infinity)
        .accessibilityIdentifier(BLAccessibilityID.Orders.listEmptyState)
        .listRowInsets(EdgeInsets())
        .listRowSeparator(.hidden)
        .listRowBackground(Color.clear)
    }

    /// 顯示日期區段標題，背景與分隔線隱藏並由列內距維持卡片間距
    ///
    /// - Parameters:
    ///   - section: 要呈現的日期區段
    ///   - index: 日期區段由新到舊的序位，0 為清單的第一個區段
    /// - Returns: 日期標題列
    func dateHeader(_ section: OrderListDateSection, index: Int) -> some View {
        Text(
            section.title,
            format: .orderDateSectionTitle(timeZone: viewState.timeZone, locale: locale)
        )
        .padding(.horizontal, LKSpacing.spacing16)
        .font(LKFont.footnote.weight(.semibold))
        .foregroundStyle(LKColor.textSecondary)
        .accessibilityAddTraits(.isHeader)
        .accessibilityIdentifier(BLAccessibilityID.Orders.dateHeader(index: index))
        .listRowInsets(
            EdgeInsets(
                top: index == 0
                    ? LKSpacing.spacing0
                    : LKSpacing.spacing12 - BLCardRowMetrics.edgeRoom,
                leading: LKSpacing.spacing0,
                bottom: LKSpacing.spacing8 - BLCardRowMetrics.edgeRoom,
                trailing: LKSpacing.spacing0
            )
        )
        .listRowSeparator(.hidden)
        .listRowBackground(Color.clear)
    }

    /// 在多選模式中以日期共用卡片呈現可勾選列
    ///
    /// - Parameters:
    ///   - item: 要呈現的訂單
    ///   - position: 訂單在日期卡片中的位置
    /// - Returns: 帶卡片樣式的多選清單列
    func selectableRow(item: OrderListItem, position: BLCardRowPosition) -> some View {
        OrderSelectableRow(
            item: item,
            isSelected: viewState.selectedOrderIDs.contains(item.id),
            isShowingDate: false
        ) {
            send(OrderListIntent.OrderSelectionToggled(orderId: item.id))
        }
        .listRowInsets(position.cardRowInsets(dividerHeight: pixelLength))
        .listRowSeparator(.hidden)
        .listRowBackground(cardRowBackground(position: position))
    }

    /// 為日期卡片內的列提供共用表面，列間分隔線對齊訂單列文字起點
    ///
    /// - Parameter position: 訂單在日期卡片中的位置
    /// - Returns: 外觀取自 `LKCard` 的列背景
    func cardRowBackground(position: BLCardRowPosition) -> some View {
        OrderCardRowBackground(
            position: position,
            horizontalInset: BLCardRowMetrics.horizontalInset,
            dividerLeadingInset: OrderRowView.dividerInset
        )
    }

    /// 顯示一般訂單列，點擊更新原生選取，長按顯示列選單
    ///
    /// - Parameters:
    ///   - item: 要呈現的訂單
    ///   - position: 訂單在日期卡片中的位置
    /// - Returns: 連結至 split 詳情選取的訂單列
    @ViewBuilder
    func navigableRow(item: OrderListItem, position: BLCardRowPosition) -> some View {
        NavigationLink(value: item.id) {
            OrderRowView(content: item.content, isShowingDate: false)
                .padding(.horizontal, LKSpacing.spacing16)
                .padding(.vertical, LKSpacing.spacing4)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .navigationLinkIndicatorVisibility(.hidden)
        .accessibilityIdentifier(BLAccessibilityID.Orders.row(orderID: item.id))
        .contextMenu {
            OrderDetailRowMenu(canMerge: item.canMerge) {
                send(OrderListIntent.MergeOrderTapped(orderId: item.id))
            } onDelete: {
                send(OrderListIntent.DeleteOrderTapped(orderId: item.id))
            }
        }
        .listRowInsets(position.cardRowInsets(dividerHeight: pixelLength))
        .listRowSeparator(.hidden)
        .listRowBackground(cardRowBackground(position: position))
    }
}

// MARK: - Nested Types

private extension OrdersCompactListView {

    /// 這個畫面送給共用 Store 的意圖
    typealias OrderListIntent = SharedPresentation.orderlist.OrderListIntent
}

// MARK: - Private Method

private extension OrdersCompactListView {

    /// 清單的原生選取；多選模式以勾選取代，不使用原生選取
    var listSelection: Binding<LedgerOrder.ID?>? {
        viewState.isSelecting ? nil : selection.binding
    }
}

// MARK: - Preview

#if DEBUG

/// 組出預覽用的窄版訂單清單
///
/// - Parameter viewState: 預覽顯示的固定內容
/// - Returns: 帶導覽列的窄版訂單清單
@MainActor private func compactListPreview(_ viewState: OrderListViewState) -> some View {
    NavigationStack {
        OrdersCompactListView(
            selection: ListSelection(read: { nil }, write: { _ in }),
            viewState: viewState,
            send: { _ in }
        )
    }
}

#Preview("窄版訂單清單載入中") {
    compactListPreview(.makeSample(loadState: .loading))
}

#Preview("窄版訂單清單載入失敗") {
    compactListPreview(
        .makeSample(loadState: .failed("orders.general.message.ordersLoadedTry"))
    )
}

#Preview("窄版訂單清單無符合訂單") {
    compactListPreview(.makeSample())
}

#Preview("窄版訂單清單有資料") {
    compactListPreview(.sample)
}

#Preview("窄版訂單清單多選模式") {
    compactListPreview(
        .makeSample(
            orders: LedgerOrder.sampleOrders,
            isSelecting: true,
            selectedOrderIDs: [LedgerOrder.sampleOrders[0].id]
        )
    )
}

#endif
