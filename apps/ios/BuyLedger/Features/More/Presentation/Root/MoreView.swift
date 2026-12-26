//
//  MoreView.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/5/1.
//

import BuyLedgerSharedPresentation
import ComposableArchitecture
import SwiftUI

/// 更多分頁的入口清單與目前工具的分欄畫面
struct MoreView: View {

    // MARK: - Properties

    /// 畫面的狀態與事件來源，由父層建立後傳入
    @Bindable var store: StoreOf<MoreFeature>

    /// 根殼層傳入的顯示語系
    let language: AppLanguage

    // MARK: - Body

    /// 入口清單為內容欄，目前工具為詳情欄；寬度不足時由系統收合為堆疊
    var body: some View {
        NavigationSplitView {
            entryList
        } detail: {
            detailContent
        }
        // 主檔表單與提示掛在分欄層：詳情欄內的呈現在摺展時會被系統重新呈現，草稿與確認框會失去對應的呈現
        .background {
            lookupPresentations
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(BLAccessibilityID.Common.selectedItem(.more))
        .accessibilityValue(Text(verbatim: selectedRowKey))
    }
}

// MARK: - Private Views

private extension MoreView {

    /// 工具、管理項目與設定的入口清單，選取值由目前工具推導；使用者選取時只送出入口意圖
    var entryList: some View {
        List(
            selection: Binding {
                store.currentEntry
            } set: {
                store.send(.view(.entrySelected($0)))
            }
        ) {
            Section("orders.list.label.tools") {
                entryRow(.fx)
            }

            Section("orders.detail.label.manage") {
                entryRow(.customers)

                entryRow(.orderSources)

                entryRow(.categories)

                entryRow(.paymentMethods)

                entryRow(.feeItems)

                entryRow(.reconciliationStatuses)

                entryRow(.quote)
            }

            Section {
                entryRow(.settings)
            } header: {
                Text(verbatim: "App")
            }
        }
        .navigationSplitViewColumnWidth(min: 260, ideal: 300, max: 360)
        .listStyle(.insetGrouped)
        .navigationLinkIndicatorVisibility(.hidden)
        .accessibilityIdentifier(BLAccessibilityID.More.root)
        .rootNavigationTitle("common.action.label.more", language: language)
    }

    /// 建立可被選取的入口列，選取時標記為已選取，箭頭自繪以對齊基準外觀
    ///
    /// - Parameter entry: 更多頁目的地
    /// - Returns: 對應目的地的列
    func entryRow(_ entry: MoreFeature.Entry) -> some View {
        NavigationLink(value: entry) {
            HStack {
                // 標題不指定前景色，讓選取列由系統套用對應的單色前景
                Label {
                    Text(entryTitle(for: entry))
                        .font(BLTypographyStyle.body.font.weight(.medium))
                } icon: {
                    Image(systemName: entrySystemImage(for: entry))
                        .font(BLTypographyStyle.body.font)
                        .foregroundStyle(entryTint(for: entry))
                }

                Spacer()

                Image(systemName: "chevron.right")
                    .font(BLTypographyStyle.footnote.font.weight(.semibold))
                    .foregroundStyle(.blSecondaryLabel)
                    .accessibilityHidden(true)
            }
        }
        .accessibilityIdentifier(BLAccessibilityID.More.row(rowKey(for: entry)))
        .accessibilityAddTraits(store.currentEntry == entry ? .isSelected : [])
    }

    /// 目前工具的導覽宿主；沒有目前工具時顯示未選取提示
    @ViewBuilder
    var detailContent: some View {
        if let pathID = store.path.ids.last,
           let toolStore = store.scope(\.path[id: pathID], action: \.path[id: pathID]) {
            toolNavigation(for: toolStore)
                // 切換工具時重建堆疊，清掉前一個工具推入的子頁；同一工具重選 ID 不變
                .id(pathID)
        } else {
            ContentUnavailableView(
                "common.navigation.detailEmptyState",
                systemImage: "square.grid.2x2",
                description: Text("common.navigation.selectItemPrompt")
            )
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(.blBackground)
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier(BLAccessibilityID.Common.detailEmptyState)
        }
    }

    /// 目前工具的導覽堆疊；設定頁由父層推入資料遷移狀態頁，有自己的堆疊
    ///
    /// - Parameter destinationStore: 目前工具的導覽元素 store
    /// - Returns: 目前工具與它推入的子頁
    @ViewBuilder
    func toolNavigation(for destinationStore: StoreOf<MoreFeature.Path>) -> some View {
        switch destinationStore.case {
        case .settings(let settingsStore):
            settingsNavigation(for: settingsStore)

        case .categoryManagement, .customers, .feeItemManagement, .fx, .orderSourceManagement,
            .paymentMethodManagement, .quote, .reconciliationStatusManagement:
            NavigationStack {
                toolContent(for: destinationStore)
            }
        }
    }

    /// 設定頁與資料遷移狀態頁的導覽堆疊
    ///
    /// 訂閱共用 Store 的容器在堆疊之外，推入子頁時設定頁仍收得到輸出
    ///
    /// - Parameter settingsStore: 設定頁的導覽元素 store
    /// - Returns: 設定頁與它推入的子頁
    func settingsNavigation(
        for settingsStore: StoreOf<MoreFeature.SettingsElement>
    ) -> some View {
        SharedStoreElementView(store: settingsStore) { host, send in
            NavigationStack(path: settingsPath(send: send)) {
                SettingsView(host: host, send: send)
                    .navigationDestination(for: SettingsView.Route.self) { route in
                        switch route {
                        case .migrationStatus:
                            MigrationStatusView(
                                store: store.scope(\.migrationStatus, action: \.migrationStatus)
                            )
                        }
                    }
            }
        }
    }

    /// 依目前工具的種類呈現對應畫面
    ///
    /// - Parameter destinationStore: 目前工具的導覽元素 store
    /// - Returns: 對應工具的畫面
    @ViewBuilder
    func toolContent(for destinationStore: StoreOf<MoreFeature.Path>) -> some View {
        switch destinationStore.case {
        case .categoryManagement(let categoryStore):
            SharedStoreElementView(store: categoryStore) { host, send in
                LookupManagementView(kind: .category, viewState: host.viewState, send: send)
            }

        case .customers(let customersStore):
            SharedStoreElementView(store: customersStore) { host, send in
                CustomersView(viewState: host.viewState, send: send)
            }

        case .fx(let fxStore):
            SharedStoreElementView(store: fxStore) { host, send in
                FxView(host: host, send: send)
            }

        case .orderSourceManagement(let orderSourceStore):
            SharedStoreElementView(store: orderSourceStore) { host, send in
                OrderSourceManagementView(viewState: host.viewState, send: send)
            }

        case .paymentMethodManagement(let paymentMethodStore):
            SharedStoreElementView(store: paymentMethodStore) { host, send in
                PaymentMethodManagementView(viewState: host.viewState, send: send)
            }

        case .feeItemManagement(let feeItemStore):
            SharedStoreElementView(store: feeItemStore) { host, send in
                FeeItemManagementView(viewState: host.viewState, send: send)
            }

        case .quote(let quoteStore):
            SharedStoreElementView(store: quoteStore) { host, send in
                QuoteView(host: host, send: send)
            }

        case .reconciliationStatusManagement(let statusStore):
            SharedStoreElementView(store: statusStore) { host, send in
                LookupManagementView(
                    kind: .reconciliationStatus,
                    viewState: host.viewState,
                    send: send
                )
            }

        case .settings:
            // 設定頁有自己的導覽堆疊，由 `settingsNavigation(for:)` 呈現
            EmptyView()
        }
    }

    /// 目前工具為主檔管理時的表單與提示宿主，其他工具或沒有選取時不呈現
    @ViewBuilder
    var lookupPresentations: some View {
        if let pathID = store.path.ids.last,
           let toolStore = store.scope(\.path[id: pathID], action: \.path[id: pathID]) {
            switch toolStore.case {
            case .categoryManagement(let categoryStore):
                SharedStoreElementView(store: categoryStore) { host, send in
                    LookupManagementPresentations(kind: .category, host: host, send: send)
                }

            case .orderSourceManagement(let orderSourceStore):
                SharedStoreElementView(store: orderSourceStore) { host, send in
                    OrderSourceManagementPresentations(host: host, send: send)
                }

            case .paymentMethodManagement(let paymentMethodStore):
                SharedStoreElementView(store: paymentMethodStore) { host, send in
                    PaymentMethodManagementPresentations(host: host, send: send)
                }

            case .feeItemManagement(let feeItemStore):
                SharedStoreElementView(store: feeItemStore) { host, send in
                    FeeItemManagementPresentations(host: host, send: send)
                }

            case .reconciliationStatusManagement(let statusStore):
                SharedStoreElementView(store: statusStore) { host, send in
                    LookupManagementPresentations(
                        kind: .reconciliationStatus,
                        host: host,
                        send: send
                    )
                }

            case .customers, .fx, .quote, .settings:
                EmptyView()
            }
        }
    }
}

// MARK: - Private Method

private extension MoreView {

    /// 設定頁堆疊的綁定：推入子頁時把意圖交給共用 Store，由它的輸出決定推入；返回時通知父層
    ///
    /// - Parameter send: 把意圖交給設定頁的共用 Store，並立即交出新的輸出
    /// - Returns: 設定頁之上的子頁
    func settingsPath(
        send: @escaping @MainActor (
            _ intent: any SharedPresentation.settings.SettingsIntent
        ) -> Void
    ) -> Binding<[SettingsView.Route]> {
        Binding {
            store.isMigrationStatusPresented ? [.migrationStatus] : []
        } set: { path in
            guard path.isEmpty == store.isMigrationStatusPresented else {
                return
            }
            if path.isEmpty {
                store.send(.view(.migrationStatusDismissed))
            } else {
                send(SharedPresentation.settings.SettingsIntent.MigrationStatusTapped.shared)
            }
        }
    }

    /// 目前工具對應的目的地 key，未開啟工具時為空字串
    var selectedRowKey: String {
        guard let entry = store.currentEntry else {
            return ""
        }
        return rowKey(for: entry).rawValue
    }

    /// 回傳更多頁目的地的標題
    ///
    /// - Parameter entry: 更多頁目的地
    /// - Returns: 目的地標題
    func entryTitle(for entry: MoreFeature.Entry) -> LocalizedStringResource {
        switch entry {
        case .fx:
            return "settings.more.label.exchangeRates"

        case .customers:
            return "settings.more.label.customers"

        case .quote:
            return "settings.more.label.quoteCalculator"

        case .orderSources:
            return LookupCatalogKind.orderSource.entryTitle

        case .categories:
            return LookupCatalogKind.category.entryTitle

        case .paymentMethods:
            return LookupCatalogKind.paymentMethod.entryTitle

        case .feeItems:
            return LookupCatalogKind.feeItem.entryTitle

        case .reconciliationStatuses:
            return LookupCatalogKind.reconciliationStatus.entryTitle

        case .settings:
            return "orders.edit.title.settings"
        }
    }

    /// 回傳更多頁目的地的 SF Symbol
    ///
    /// - Parameter entry: 更多頁目的地
    /// - Returns: 對應的 SF Symbol 名稱
    func entrySystemImage(for entry: MoreFeature.Entry) -> String {
        switch entry {
        case .fx:
            return "dollarsign.arrow.circlepath"

        case .customers:
            return "person.2"

        case .quote:
            return "function"

        case .orderSources:
            return LookupCatalogKind.orderSource.systemImage

        case .categories:
            return LookupCatalogKind.category.systemImage

        case .paymentMethods:
            return LookupCatalogKind.paymentMethod.systemImage

        case .feeItems:
            return LookupCatalogKind.feeItem.systemImage

        case .reconciliationStatuses:
            return LookupCatalogKind.reconciliationStatus.systemImage

        case .settings:
            return "gear"
        }
    }

    /// 回傳更多頁目的地的圖示色彩
    ///
    /// - Parameter entry: 更多頁目的地
    /// - Returns: 對應的圖示色彩
    func entryTint(for entry: MoreFeature.Entry) -> Color {
        switch entry {
        case .fx:
            return .blAccent

        case .customers:
            return .blPurple

        case .quote:
            return .blGreen

        case .orderSources:
            return .blTeal

        case .categories:
            return .blOrange

        case .paymentMethods:
            return .blRed

        case .feeItems:
            return .blPink

        case .reconciliationStatuses:
            return .blIndigo

        case .settings:
            return .blSecondaryLabel
        }
    }

    /// 回傳入口對應的列識別 key
    ///
    /// - Parameter entry: 更多頁目的地
    /// - Returns: 與 accessibility 列識別一致的 key
    func rowKey(for entry: MoreFeature.Entry) -> BLAccessibilityID.More.Row {
        switch entry {
        case .fx:
            return .fx

        case .customers:
            return .customers

        case .quote:
            return .quote

        case .orderSources:
            return .orderSources

        case .categories:
            return .categories

        case .paymentMethods:
            return .paymentMethods

        case .feeItems:
            return .feeItems

        case .reconciliationStatuses:
            return .reconciliationStatuses

        case .settings:
            return .settings
        }
    }
}

// MARK: - Preview

#Preview("common.action.label.more") {
    MoreView(
        store: Store(initialState: MoreFeature.State(appVersion: "1.0")) {
            MoreFeature()
        },
        language: .traditionalChinese
    )
}
