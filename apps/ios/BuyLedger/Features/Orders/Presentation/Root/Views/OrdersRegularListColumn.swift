//
//  OrdersRegularListColumn.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/10/5.
//

import BuyLedgerSharedPresentation
import LeoKit
import SwiftUI

/// 寬版 (iPad 全螢幕) 訂單瀏覽的清單欄，上方是篩選區，下方是卡片化的訂單列
struct OrdersRegularListColumn: View {

    // MARK: - Properties

    /// 目前使用的動態字級大小
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// App 根層依語言偏好注入的 `locale`
    @Environment(\.locale) private var locale

    /// 分隔線的高度，列內距保留此高度給卡片內分隔線
    @Environment(\.pixelLength) private var pixelLength

    /// 清單欄可用的垂直尺寸分類
    ///
    /// - Note: 高度不足 (compact) 時收合日期、付款方式、類別與清除篩選，改由統一篩選鈕呈現
    @Environment(\.verticalSizeClass) private var verticalSizeClass

    /// 清單的原生選取，由持有導覽的父層提供
    let selection: ListSelection

    /// 訂單清單共用 Store 的宿主，提供畫面的值與選單的綁定
    let host: OrderListStoreFactory.Host

    /// 把使用者的操作交給訂單清單的共用 Store
    let send: @MainActor (_ intent: any SharedPresentation.orderlist.OrderListIntent) -> Void

    // MARK: - Body

    /// 清單欄骨架：一般字級固定篩選區於頂部，輔助字級時篩選區隨清單捲動，避免被壓縮重疊
    var body: some View {
        VStack(spacing: LKSpacing.spacing0) {
            if !dynamicTypeSize.isAccessibilitySize {
                listHeader
            }

            List(selection: listSelection) {
                if dynamicTypeSize.isAccessibilitySize {
                    listHeader
                        .listRowInsets(EdgeInsets())
                        .listRowSeparator(.hidden)
                        .listRowBackground(Color.clear)
                }

                listContent
            }
            .contentMargins(
                .bottom,
                LKSpacing.spacing12 - BLCardRowMetrics.edgeRoom,
                for: .scrollContent
            )
            .listStyle(.plain)
            .environment(\.defaultMinListRowHeight, 0)
            .scrollContentBackground(.hidden)
            .background(LKColor.bgCanvas)
            .accessibilityIdentifier(BLAccessibilityID.Orders.listRoot)
            .scrollDismissesKeyboard(.interactively)
        }
        .background(LKColor.bgCanvas)
    }
}

// MARK: - Private Views

private extension OrdersRegularListColumn {

    /// 清單上方的多選筆數、篩選與清除入口
    var listHeader: some View {
        VStack(alignment: .leading, spacing: LKSpacing.spacing12) {
            if host.viewState.isSelecting {
                selectionSummary
            }

            OrdersFilterControlsView(
                viewState: host.viewState,
                send: send,
                isUnifiedFilterTriggerShown: verticalSizeClass == .compact,
                statusChipHorizontalInset: LKSpacing.spacing0,
                unifiedFilterHorizontalInset: LKSpacing.spacing0
            )

            if verticalSizeClass != .compact {
                let paymentMethodNames = host.viewState.availablePaymentMethods
                dateChipStrip

                if !paymentMethodNames.isEmpty {
                    paymentMethodFilterTrigger(names: paymentMethodNames)
                }

                if host.viewState.hasAvailableCategories {
                    categoryFilterTrigger
                }

                clearFiltersButton
            }
        }
        .padding(.top, LKSpacing.spacing8)
        .padding(.horizontal, listHorizontalInset)
        .padding(.bottom, LKSpacing.spacing12 - BLCardRowMetrics.edgeRoom)
    }

    /// 多選模式的已選筆數，與 iPhone 多選標題同一份文字
    ///
    /// - Note: 直向清單欄放不下 inline 標題與多選工具列，筆數改顯示在這裡
    var selectionSummary: some View {
        Text(verbatim: AppLanguage(locale: locale).resolve(host.viewState.navigationTitle))
            .font(LKFont.headline)
            .foregroundStyle(LKColor.textPrimary)
            .accessibilityIdentifier(BLAccessibilityID.Orders.selectionSummary)
    }

    /// 可橫向捲動的日期區間篩選列
    var dateChipStrip: some View {
        ScrollView(.horizontal) {
            HStack(spacing: LKSpacing.spacing8) {
                ForEach(OrderDatePeriod.orderBrowsingCases) {
                    dateChip($0)
                }
            }
        }
        .scrollIndicators(.hidden)
    }

    /// 顯示並切換單一日期區間篩選
    ///
    /// - Parameter period: 要呈現的日期區間
    /// - Returns: 日期區間篩選按鈕
    func dateChip(_ period: OrderDatePeriod) -> some View {
        LKChip(
            AppLanguage(locale: locale).resolve(period.title),
            isSelected: host.viewState.datePeriod == period,
            systemImage: "calendar"
        ) {
            send(OrderListIntent.DatePeriodSelected(period: period.sharedDatePeriod))
        }
        .accessibilityIdentifier(BLAccessibilityID.Orders.dateChip(period.id))
    }

    /// 顯示付款方式單選選單，選取後立即套用，前置勾號由系統選擇器提供
    ///
    /// - Parameter names: 可供選取的付款方式名稱清單
    /// - Returns: 付款方式選單視圖
    func paymentMethodFilterTrigger(names: [String]) -> some View {
        Menu {
            Picker(selection: selectedPaymentMethod) {
                Text("common.action.label.all")
                    .tag(nil as String?)
                    .accessibilityIdentifier(BLAccessibilityID.Orders.paymentMethodMenuAllOption)
                    .accessibilityAddTraits(
                        host.viewState.selectedPaymentMethod == nil ? .isSelected : []
                    )

                ForEach(names, id: \.self) {
                    Text($0)
                        .tag(Optional($0))
                        .accessibilityIdentifier(
                            BLAccessibilityID.Orders.paymentMethodMenuOption($0)
                        )
                        .accessibilityAddTraits(
                            host.viewState.selectedPaymentMethod == $0 ? .isSelected : []
                        )
                }
            } label: {
                Text("orders.list.label.selectPaymentMethod")
            }
            .pickerStyle(.inline)
            .labelsHidden()
        } label: {
            OrdersFilterTriggerLabel(
                systemImage: "creditcard",
                title: host.viewState.paymentMethodFilterTitle(
                    language: AppLanguage(locale: locale)
                )
            )
        }
        .menuStyle(.button)
        .buttonStyle(
            .lk(host.viewState.hasPaymentMethodFilter ? .tonal : .secondary, fullWidth: true)
        )
        .menuIndicator(.hidden)
        .menuOrder(.fixed)
        .accessibilityAddTraits(host.viewState.hasPaymentMethodFilter ? .isSelected : [])
        .accessibilityIdentifier(BLAccessibilityID.Orders.paymentMethodMenuButton)
    }

    /// 商品類別篩選的觸發鈕，顯示目前選取的類別，沒有選取時顯示「全部」
    var categoryFilterTrigger: some View {
        Button {
            send(OrderListIntent.CategoryPickerTapped.shared)
        } label: {
            OrdersFilterTriggerLabel(
                systemImage: "tag",
                title: host.viewState.categoryFilterTitle(language: AppLanguage(locale: locale))
            )
        }
        .buttonStyle(.lk(host.viewState.hasCategoryFilter ? .tonal : .secondary, fullWidth: true))
        .accessibilityAddTraits(host.viewState.hasCategoryFilter ? .isSelected : [])
        .accessibilityIdentifier(BLAccessibilityID.Orders.categoryFilterButton)
    }

    /// 立即清除三項篩選的按鈕，原本皆為預設時由系統停用
    var clearFiltersButton: some View {
        Button {
            send(OrderListIntent.FiltersCleared.shared)
        } label: {
            Label("orders.filter.button.clearFilters", systemImage: "arrow.counterclockwise")
                .fixedSize(horizontal: false, vertical: true)
                .labelStyle(.titleAndIcon)
        }
        .buttonStyle(.lk(.plain))
        .disabled(!host.viewState.hasActiveFilters)
        .accessibilityIdentifier(BLAccessibilityID.Orders.clearFiltersButton)
    }

    /// 清單欄的捲動內容，依載入狀態顯示載入中、失敗訊息與重試鍵，或載入完成後的清單
    @ViewBuilder
    var listContent: some View {
        switch host.viewState.loadState {
        case .loading:
            ProgressView("orders.list.label.loadOrders")
                .frame(maxWidth: .infinity, alignment: .center)
                .padding(.top, LKSpacing.spacing16)
                .accessibilityIdentifier(BLAccessibilityID.Orders.listLoading)
                .listRowInsets(EdgeInsets())
                .listRowSeparator(.hidden)
                .listRowBackground(Color.clear)

        case .failed(let message):
            OrdersListLoadFailureRow(horizontalInset: listHorizontalInset, message: message) {
                send(OrderListIntent.RetryRequested.shared)
            }
            .listRowInsets(EdgeInsets())
            .listRowSeparator(.hidden)
            .listRowBackground(Color.clear)

        case .loaded:
            loadedContent
        }
    }

    /// 載入完成後依沒有符合的訂單與有訂單兩種情況切換
    @ViewBuilder
    var loadedContent: some View {
        let items = host.viewState.items

        if items.isEmpty {
            LKEmptyState(
                AppLanguage(locale: locale).resolve("orders.list.label.noMatchingOrders"),
                systemImage: "tray"
            )
            .padding(.top, LKSpacing.spacing24)
                .accessibilityIdentifier(BLAccessibilityID.Orders.listEmptyState)
                .listRowInsets(EdgeInsets())
                .listRowSeparator(.hidden)
                .listRowBackground(Color.clear)
        } else {
            ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                let position = BLCardRowPosition(index: index, count: items.count)

                if host.viewState.isSelecting {
                    selectableRow(item: item, position: position)
                } else {
                    navigableRow(item: item, position: position)
                }
            }
        }
    }

    /// 顯示多選模式的可勾選訂單列
    ///
    /// - Parameters:
    ///   - item: 要呈現的訂單
    ///   - position: 訂單在卡片中的位置
    /// - Returns: 帶卡片樣式的多選清單列
    func selectableRow(item: OrderListItem, position: BLCardRowPosition) -> some View {
        OrderSelectableRow(
            item: item,
            isSelected: host.viewState.selectedOrderIDs.contains(item.id)
        ) {
            send(OrderListIntent.OrderSelectionToggled(orderId: item.id))
        }
        .listRowInsets(cardRowInsets(position: position))
        .listRowSeparator(.hidden)
        .listRowBackground(cardRowBackground(position: position))
    }

    /// 為清單中的訂單列提供共用卡片表面與分隔線
    ///
    /// - Parameter position: 訂單在卡片中的位置
    /// - Returns: 與設計系統卡片一致的列背景，水平內距與列內距相同
    func cardRowBackground(position: BLCardRowPosition) -> some View {
        OrderCardRowBackground(
            position: position,
            horizontalInset: LKSpacing.spacing12,
            dividerLeadingInset: OrderRowView.dividerInset
        )
    }

    /// 顯示一般訂單列，點擊更新原生選取，長按顯示合併與刪除選單
    ///
    /// 選取的列外觀和其他列相同，只以選取特徵讓輔助技術辨識
    ///
    /// - Parameters:
    ///   - item: 要呈現的訂單
    ///   - position: 訂單在卡片中的位置
    /// - Returns: 連結至 split 詳情選取的訂單列
    func navigableRow(item: OrderListItem, position: BLCardRowPosition) -> some View {
        let isSelected = selection.current == item.id

        return NavigationLink(value: item.id) {
            OrderRowView(content: item.content)
                .padding(.horizontal, LKSpacing.spacing16)
                .padding(.vertical, LKSpacing.spacing4)
                // 選取時系統會把預設前景改為單色，固定文字色避免白字疊在淺色底上
                .foregroundStyle(LKColor.textPrimary)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .navigationLinkIndicatorVisibility(.hidden)
        .accessibilityIdentifier(BLAccessibilityID.Orders.row(orderID: item.id))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .contextMenu {
            OrderRowMenu(canMerge: item.canMerge) {
                send(OrderListIntent.MergeOrderTapped(orderId: item.id))
            } onDelete: {
                send(OrderListIntent.DeleteOrderTapped(orderId: item.id))
            }
        }
        .listRowInsets(cardRowInsets(position: position))
        .listRowSeparator(.hidden)
        .listRowBackground(cardRowBackground(position: position))
    }
}

// MARK: - Nested Types

private extension OrdersRegularListColumn {

    /// 這個畫面送給共用 Store 的意圖
    typealias OrderListIntent = SharedPresentation.orderlist.OrderListIntent
}

// MARK: - Private Method

private extension OrdersRegularListColumn {

    /// 清單的原生選取；多選模式以勾選取代，不使用原生選取
    var listSelection: Binding<LedgerOrder.ID?>? {
        host.viewState.isSelecting ? nil : selection.binding
    }

    /// 付款方式選單的綁定
    var selectedPaymentMethod: Binding<String?> {
        host.binding(
            { $0.selectedPaymentMethod },
            send: { OrderListIntent.PaymentMethodSelected(paymentMethod: $0) }
        )
    }

    /// 篩選區與載入失敗列共用的水平內距，高度不足 (compact) 時與窄版相同
    var listHorizontalInset: CGFloat {
        verticalSizeClass == .compact ? LKSpacing.spacing16 : LKSpacing.spacing12
    }

    /// 計算寬版清單的列內距，卡片水平內距為 `LKSpacing.spacing12`，與窄版的預設不同
    ///
    /// - Parameter position: 訂單在卡片中的位置
    /// - Returns: 列內距
    func cardRowInsets(position: BLCardRowPosition) -> EdgeInsets {
        position.cardRowInsets(dividerHeight: pixelLength, horizontalInset: LKSpacing.spacing12)
    }
}

// MARK: - Preview

#if DEBUG

/// 組出預覽用的訂單清單欄
///
/// - Parameter viewState: 預覽顯示的固定內容
/// - Returns: 沒有選取訂單的訂單清單欄
@MainActor private func regularColumnPreview(_ viewState: OrderListViewState) -> some View {
    OrdersRegularListColumn(
        selection: ListSelection(read: { nil }, write: { _ in }),
        host: OrderListStoreFactory.Handle(fixed: viewState).host,
        send: { _ in }
    )
}

#Preview("訂單清單欄載入中") {
    regularColumnPreview(.makeSample(loadState: .loading))
}

#Preview("訂單清單欄載入失敗") {
    regularColumnPreview(
        .makeSample(loadState: .failed("orders.general.message.ordersLoadFailed"))
    )
}

#Preview("訂單清單欄無符合訂單") {
    regularColumnPreview(.makeSample())
}

#Preview("訂單清單欄有資料") {
    regularColumnPreview(.sample)
}

#endif
