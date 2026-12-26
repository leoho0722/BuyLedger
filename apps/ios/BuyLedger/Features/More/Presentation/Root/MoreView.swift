//
//  MoreView.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/5/1.
//

import LeoKit
import SwiftUI

/// 更多分頁的入口清單與目前工具的分欄畫面
struct MoreView: View {

    // MARK: - Properties

    /// 決定目前工具的 Coordinator
    @Environment(MoreCoordinator.self) private var coordinator

    /// App 根層依語言偏好注入的 `locale`
    @Environment(\.locale) private var locale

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

    /// 工具、管理項目與設定的入口清單，選取值由目前工具推導
    var entryList: some View {
        List(
            selection: Binding {
                coordinator.currentEntry
            } set: { entry in
                coordinator.select(entry)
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
    func entryRow(_ entry: MoreCoordinator.Entry) -> some View {
        NavigationLink(value: entry) {
            HStack {
                // 標題不指定前景色，讓選取列由系統套用對應的單色前景
                Label {
                    Text(entryTitle(for: entry))
                        .font(LKFont.body.weight(.medium))
                } icon: {
                    Image(systemName: entrySystemImage(for: entry))
                        .font(LKFont.body)
                        .foregroundStyle(entryTint(for: entry))
                }

                Spacer()

                Image(systemName: "chevron.right")
                    .font(LKFont.labelSm)
                    .foregroundStyle(LKColor.textSecondary)
                    .accessibilityHidden(true)
            }
        }
        .accessibilityIdentifier(BLAccessibilityID.More.row(rowKey(for: entry)))
        .accessibilityAddTraits(coordinator.currentEntry == entry ? .isSelected : [])
    }

    /// 目前工具的導覽宿主；沒有目前工具時顯示未選取提示
    @ViewBuilder
    var detailContent: some View {
        if let route = coordinator.path.last {
            coordinator.destination(for: route)
                // 切換工具時重建堆疊，清掉前一個工具推入的子頁；同一工具重選時識別值不變
                .id(route.id)
        } else {
            LKEmptyState(
                AppLanguage.resolve("common.navigation.detailEmptyState", locale: locale),
                systemImage: "square.grid.2x2",
                message: AppLanguage.resolve("common.navigation.selectItemPrompt", locale: locale)
            )
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(LKColor.bgCanvas)
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier(BLAccessibilityID.Common.detailEmptyState)
        }
    }

    /// 目前工具為主檔管理時的表單與提示宿主，其他工具或沒有選取時不呈現
    @ViewBuilder
    var lookupPresentations: some View {
        if let route = coordinator.path.last {
            coordinator.lookupPresentations(for: route)
        }
    }
}

// MARK: - Private Method

private extension MoreView {

    /// 目前工具對應的目的地 key，未開啟工具時為空字串
    var selectedRowKey: String {
        guard let entry = coordinator.currentEntry else {
            return ""
        }
        return rowKey(for: entry).rawValue
    }

    /// 回傳更多頁目的地的標題
    ///
    /// - Parameter entry: 更多頁目的地
    /// - Returns: 目的地標題
    func entryTitle(for entry: MoreCoordinator.Entry) -> LocalizedStringResource {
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
    func entrySystemImage(for entry: MoreCoordinator.Entry) -> String {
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
    func entryTint(for entry: MoreCoordinator.Entry) -> Color {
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
    func rowKey(for entry: MoreCoordinator.Entry) -> BLAccessibilityID.More.Row {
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

#if DEBUG

#Preview("common.action.label.more") {
    @Previewable @State var coordinator = MoreCoordinator(
        factories: .previewValue,
        appVersion: "1.0",
        legacyData: { .imported },
        makeMigrationStatusModel: { MigrationStatusModel(fixed: MigrationStatusViewState()) },
        navigate: { _ in },
        preferencesChanged: { _ in }
    )

    MoreView(language: .traditionalChinese)
        .environment(coordinator)
}

#endif
