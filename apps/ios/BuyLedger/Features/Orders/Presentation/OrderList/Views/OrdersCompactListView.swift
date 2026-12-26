//
//  OrdersCompactListView.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/10/9.
//

import ComposableArchitecture
import SwiftUI

/// 窄版訂單清單的篩選列、載入訊息與日期分組
struct OrdersCompactListView: View {

    // MARK: - Properties

    /// 分隔線的高度，列內距保留此高度給卡片內分隔線
    @Environment(\.pixelLength) private var pixelLength

    /// 畫面的狀態與事件來源，由父層建立後傳入
    @Bindable var store: StoreOf<OrderListFeature>

    /// 已由父層整理好的日期區段
    let sections: [OrderDateSection]

    /// 導覽 `path` 投影出的目前訂單選取；多選模式由父層傳入 `nil`
    let selection: Binding<LedgerOrder.ID?>?

    // MARK: - Body

    /// 原生清單列承載選取；每筆訂單保留卡片外觀
    var body: some View {
        List(selection: selection) {
            controls

            orderSections
        }
        .contentMargins(.bottom, BLSpacing.section - BLCardRowMetrics.edgeRoom, for: .scrollContent)
        .listStyle(.plain)
        .environment(\.defaultMinListRowHeight, 0)
        .scrollContentBackground(.hidden)
        .background(.blBackground)
        .accessibilityIdentifier(BLAccessibilityID.Orders.listRoot)
        .scrollDismissesKeyboard(.interactively)
    }
}

// MARK: - Private Views

private extension OrdersCompactListView {

    /// 篩選列沿用原本的垂直間距
    var controls: some View {
        OrdersFilterControlsView(
            store: store,
            isUnifiedFilterTriggerShown: true,
            statusChipHorizontalInset: BLSpacing.large,
            statusChipSize: .large,
            unifiedFilterHorizontalInset: BLSpacing.large
        )
        .padding(.top, BLSpacing.small)
        .padding(.bottom, BLSpacing.medium)
        .listRowInsets(EdgeInsets())
        .listRowSeparator(.hidden)
        .listRowBackground(Color.clear)
    }

    /// 依載入狀態顯示載入中、失敗訊息與重試鍵，或載入完成後的空狀態與依日期分組的訂單列
    @ViewBuilder
    var orderSections: some View {
        switch store.loadState {
        case .loading:
            ProgressView("orders.list.label.loadOrders")
                .frame(maxWidth: .infinity, alignment: .center)
                .padding(.top, BLSpacing.large)
                .accessibilityIdentifier(BLAccessibilityID.Orders.listLoading)
                .listRowInsets(EdgeInsets())
                .listRowSeparator(.hidden)
                .listRowBackground(Color.clear)

        case .failed(let message):
            OrdersListLoadFailureRow(horizontalInset: BLSpacing.large, message: message) {
                store.send(.view(.retryTapped))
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
        if sections.isEmpty {
            emptyState
        } else {
            ForEach(Array(sections.enumerated()), id: \.element.id) { sectionIndex, section in
                dateHeader(section, index: sectionIndex)

                ForEach(Array(section.orders.enumerated()), id: \.element.id) { index, order in
                    let position = BLCardRowPosition(index: index, count: section.orders.count)

                    if store.isSelecting {
                        selectableRow(order: order, position: position)
                    } else {
                        navigableRow(order: order, position: position)
                    }
                }
            }
        }
    }

    /// 沒有符合條件的訂單時顯示的空狀態
    var emptyState: some View {
        ContentUnavailableView(
            "orders.list.label.matchingOrders",
            systemImage: "tray",
            description: Text("orders.list.message.tryChangingSearch")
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
    func dateHeader(_ section: OrderDateSection, index: Int) -> some View {
        Text(verbatim: section.title)
            .padding(.horizontal, BLSpacing.large)
            .font(BLTypographyStyle.footnote.font.weight(.semibold))
            .foregroundStyle(.blSecondaryLabel)
            .accessibilityAddTraits(.isHeader)
            .accessibilityIdentifier(BLAccessibilityID.Orders.dateHeader(index: index))
            .listRowInsets(
                EdgeInsets(
                    top: index == 0 ? 0 : BLSpacing.medium - BLCardRowMetrics.edgeRoom,
                    leading: 0,
                    bottom: BLSpacing.small - BLCardRowMetrics.edgeRoom,
                    trailing: 0
                )
            )
            .listRowSeparator(.hidden)
            .listRowBackground(Color.clear)
    }

    /// 在多選模式中以日期共用卡片呈現可勾選列
    ///
    /// - Parameters:
    ///   - order: 要呈現的訂單
    ///   - position: 訂單在日期卡片中的位置
    /// - Returns: 帶卡片樣式的多選清單列
    func selectableRow(order: LedgerOrder, position: BLCardRowPosition) -> some View {
        OrderSelectableRow(store: store, isShowingDate: false, order: order)
            .listRowInsets(position.cardRowInsets(dividerHeight: pixelLength))
            .listRowSeparator(.hidden)
            .listRowBackground(cardRowBackground(position: position))
    }

    /// 為日期卡片內的列提供共用表面，列間分隔線對齊訂單列文字起點
    ///
    /// - Parameter position: 訂單在日期卡片中的位置
    /// - Returns: 與 `BLCard` 相同填色、圓角、描邊與陰影的列背景
    func cardRowBackground(position: BLCardRowPosition) -> some View {
        BLCardRowBackground(
            dividerLeadingInset: BLListMetrics.dividerInset,
            dividerTrailingInset: 0,
            horizontalInset: BLCardRowMetrics.horizontalInset,
            position: position
        )
    }

    /// 顯示一般訂單列，點擊更新原生選取，長按顯示列選單
    ///
    /// - Parameters:
    ///   - order: 要呈現的訂單
    ///   - position: 訂單在日期卡片中的位置
    /// - Returns: 連結至 split 詳情選取的訂單列
    @ViewBuilder
    func navigableRow(order: LedgerOrder, position: BLCardRowPosition) -> some View {
        NavigationLink(value: order.id) {
            OrderRowView(content: OrderRowContent(order), isShowingDate: false)
                .padding(.horizontal, BLSpacing.large)
                .padding(.vertical, BLSpacing.extraSmall)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .navigationLinkIndicatorVisibility(.hidden)
        .accessibilityIdentifier(BLAccessibilityID.Orders.row(orderID: order.id))
        .contextMenu {
            OrderDetailRowMenu(
                detail: OrderDetailFeature.State(orderID: order.id, orders: store.$orders)
            ) {
                store.send(.view(.mergeOrderTapped(order.id)))
            } onDelete: {
                store.send(.view(.deleteOrderTapped(order.id)))
            }
        }
        .listRowInsets(position.cardRowInsets(dividerHeight: pixelLength))
        .listRowSeparator(.hidden)
        .listRowBackground(cardRowBackground(position: position))
    }
}

// MARK: - Preview

#Preview("窄版訂單清單載入中") {
    OrdersCompactListView(
        store: Store(initialState: OrderListFeature.State(orders: SharedReader(value: []))) {
            OrderListFeature()
        },
        sections: [],
        selection: nil
    )
}

#Preview("窄版訂單清單載入失敗") {
    OrdersCompactListView(
        store: Store(
            initialState: OrderListFeature.State(
                orders: SharedReader(value: []),
                errorMessage: SharedReader<LocalizedStringResource?>(
                    value: "orders.general.message.ordersLoadedTry"
                )
            )
        ) {
            OrderListFeature()
        },
        sections: [],
        selection: nil
    )
}

#Preview("窄版訂單清單無符合訂單") {
    OrdersCompactListView(
        store: Store(
            initialState: OrderListFeature.State(
                orders: SharedReader(value: []),
                hasLoaded: SharedReader(value: true)
            )
        ) {
            OrderListFeature()
        },
        sections: [],
        selection: nil
    )
}

#Preview("窄版訂單清單有資料") {
    let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        return calendar
    }()
    let sections = OrderDateSection.group(
        LedgerOrder.sampleOrders,
        referenceDate: Date(timeIntervalSince1970: 1_777_507_200),
        calendar: calendar,
        locale: AppLanguage.traditionalChinese.locale
    )

    NavigationStack {
        OrdersCompactListView(
            store: Store(
                initialState: OrderListFeature.State(
                    orders: SharedReader(value: LedgerOrder.sampleOrders),
                    hasLoaded: SharedReader(value: true)
                )
            ) {
                OrderListFeature()
            },
            sections: sections,
            selection: nil
        )
    }
}
