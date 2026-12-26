//
//  OrdersView.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/5/1.
//

import ComposableArchitecture
import SwiftUI

/// 訂單功能的自適應清單與詳情分欄宿主
struct OrdersView: View {

    // MARK: - Properties

    /// 訂單宿主可用的水平尺寸分類
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    /// 畫面的狀態與事件來源，由父層建立後傳入
    @Bindable var store: StoreOf<OrdersFeature>

    /// App 目前選用的顯示語系
    let language: AppLanguage

    // MARK: - Body

    /// 以唯一詳情路徑承載 Orders split 與共用表單的分欄宿主
    var body: some View {
        NavigationSplitView {
            listContent
        } detail: {
            detailContent
        }
        .sheet(item: editFormStore, onDismiss: sendFormSheetDismissed) {
            OrderEditView(store: $0)
        }
        .sheet(item: aiSummaryStore, onDismiss: sendFormSheetDismissed) {
            SharedStoreElementView(store: $0) { host, send in
                AISummaryView(viewState: host.viewState, send: send)
            }
        }
        .sheet(item: mergeStore, onDismiss: sendFormSheetDismissed) {
            OrderMergeCandidateSheet(store: $0)
        }
        .sheet(item: filterSheetStore) {
            OrderFilterSheet(store: $0)
        }
        .sheet(item: categoryPickerStore) {
            OrderCategoryPickerSheet(store: $0)
        }
    }
}

// MARK: - Private Views

private extension OrdersView {

    /// 清單欄內容，依 Orders 自身的水平尺寸分類決定並排或單欄
    @ViewBuilder
    var listContent: some View {
        if horizontalSizeClass == .regular {
            OrdersRegularListContent(store: store, language: language)
        } else {
            OrdersCompactView(store: store, language: language)
        }
    }

    /// 目前詳情或未選取提示，alert 只掛在可見層
    var detailContent: some View {
        OrdersRegularDetailColumn(store: store)
            .alert(OrdersView.alertBinding(store: store, isDetail: true))
            .alert(OrdersView.noticeAlertBinding(store: store, isDetail: true))
    }
}

// MARK: - Nested Types

extension OrdersView {

    /// 訂單容器共用的 alert 綁定型別
    typealias AlertBinding = Binding<
        Store<
            AlertState<OrdersPresentationFeature.Destination.Alert>,
            OrdersPresentationFeature.Destination.Alert
        >?
    >
}

// MARK: - Internal Method

extension OrdersView {

    /// 提供目前可見層的 alert 綁定，另一層使用常數 `nil`
    ///
    /// - Parameters:
    ///   - store: Orders 容器的狀態與事件來源
    ///   - isDetail: 是否為目前詳情層
    /// - Returns: 目前可見層的 alert 綁定
    static func alertBinding(store: StoreOf<OrdersFeature>, isDetail: Bool) -> AlertBinding {
        guard isDetail == !store.detail.path.isEmpty else {
            return .constant(nil)
        }
        @Bindable var presentation = store.scope(\.presentation, action: \.presentation)
        return $presentation.scope(\.destination?.alert, action: \.destination.alert)
    }

    /// 提供目前可見層的獨立通知綁定
    ///
    /// - Parameters:
    ///   - store: Orders 容器的狀態與事件來源
    ///   - isDetail: 是否為目前詳情層
    /// - Returns: 目前可見層的通知綁定，另一層為常數 `nil`
    static func noticeAlertBinding(store: StoreOf<OrdersFeature>, isDetail: Bool) -> AlertBinding {
        guard isDetail == !store.detail.path.isEmpty else {
            return .constant(nil)
        }
        @Bindable var presentation = store.scope(\.presentation, action: \.presentation)
        return $presentation.scope(\.notice, action: \.notice)
    }
}

// MARK: - Private Method

private extension OrdersView {

    /// 訂單編輯表單 sheet 的子 store 綁定
    var editFormStore: Binding<StoreOf<OrderEditFeature>?> {
        $store.scope(\.presentation.destination?.edit, action: \.presentation.destination.edit)
    }

    /// AI 摘要 sheet 的子 store 綁定
    var aiSummaryStore: Binding<StoreOf<OrdersPresentationFeature.AISummaryElement>?> {
        $store.scope(
            \.presentation.destination?.aiSummary,
            action: \.presentation.destination.aiSummary
        )
    }

    /// 合併候選 sheet 的子 store 綁定
    var mergeStore: Binding<StoreOf<OrderMergeFeature>?> {
        $store.scope(\.presentation.destination?.merge, action: \.presentation.destination.merge)
    }

    /// 清單篩選 sheet 的子 store 綁定
    var filterSheetStore: Binding<StoreOf<OrderFilterFeature>?> {
        $store.scope(\.list.destination?.filterSheet, action: \.list.destination.filterSheet)
    }

    /// 類別選擇器 sheet 的子 store 綁定
    var categoryPickerStore: Binding<StoreOf<OrderCategoryPickerFeature>?> {
        $store.scope(\.list.destination?.categoryPicker, action: \.list.destination.categoryPicker)
    }

    /// 表單的關閉動畫完成後通知容器取出暫存通知
    func sendFormSheetDismissed() {
        store.send(.view(.formSheetDismissed))
    }
}

// MARK: - Preview

#Preview("訂單瀏覽") {
    let previewState: OrdersFeature.State = {
        let state = OrdersFeature.State(orders: LedgerOrder.sampleOrders)
        state.load.$hasLoaded.withLock {
            $0 = true
        }
        return state
    }()

    OrdersView(
        store: Store(initialState: previewState) {
            OrdersFeature()
        },
        language: .traditionalChinese
    )
    .environment(\.horizontalSizeClass, .regular)
}
