//
//  SnapshotOrderFilterEmptyStatesTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/10/19.
//

import Foundation
import SnapshotTesting
import SwiftUI
import Testing

@testable import BuyLedger

/// 寬版清單欄、`OrderFilterSheet` 與 `OrderCategoryPickerSheet` 的快照測試，涵蓋空狀態
@MainActor
struct SnapshotOrderFilterEmptyStatesTests {

    // MARK: - Properties

    /// 測試共用的固定時間與曆法
    private let environment = TestEnvironment()

    /// 驗證寬版清單欄在主檔與訂單都沒有付款方式與類別時，不顯示付款方式 Menu 與類別觸發鈕，畫面符合基準圖
    ///
    /// - Note: 只拍清單欄，三欄組合由 `OrdersRegularColumnScopeUITests` 守
    /// - Note: 離屏渲染的工具列與實機不同，筆數、「⋯」「+」與多選控制項由 `OrdersRegularColumnScopeUITests` 守
    @Test
    func ordersRegularListContent_寬版清單欄無付款方式與類別_符合基準圖() {
        // Given
        let order = LedgerOrder.fixture(
            id: "BL-ORDERS-OPTIONLESS-001",
            customer: LedgerCustomer(name: "", initials: "", tier: .regular),
            status: .purchased,
            date: environment.fixedNow,
            categories: [],
            paymentMethod: ""
        )
        let viewState = OrderListViewState.makeSample(orders: [order])

        // When
        let view = NavigationStack {
            OrdersRegularListContent(
                selection: ListSelection(read: { nil }, write: { _ in }),
                host: OrderListStoreFactory.Handle(fixed: viewState).host,
                send: { _ in },
                language: .traditionalChinese
            )
        }
            .environment(\.locale, AppLanguage.traditionalChinese.locale)
            .environment(\.calendar, environment.fixedCalendar())
            .environment(\.timeZone, environment.fixedCalendar().timeZone)
            .environment(\.horizontalSizeClass, .regular)
            .environment(\.verticalSizeClass, .regular)
            .frame(width: 320, height: 768)

        // Then
        assertSnapshot(of: view, as: .image)
    }

    // spectra-scenario: order-filter-sheet / Search with no matches shows the all row and an empty state
    /// 驗證 iPhone 篩選 sheet 搜尋不命中任何類別時，只剩「全部」列與沒有符合的類別空狀態列，畫面符合基準圖
    @Test
    func orderFilterSheet_搜尋無符合類別_符合基準圖() {
        // Given
        let sheet = OrderFilterSheetContent(
            datePeriod: .all,
            selectedCategories: [],
            selectedPaymentMethod: nil,
            searchText: "無此類別",
            categoryGroups: [],
            hasActiveFilters: false,
            hasUnappliedChanges: false,
            isDiscardConfirmationPresented: false
        )
        let viewState = OrderListViewState.makeSample(filterSheet: sheet)

        // When
        let view = OrderFilterSheet(
            host: OrderListStoreFactory.Handle(fixed: viewState).host,
            presentedSheet: sheet,
            send: { _ in }
        )
            .environment(\.locale, AppLanguage.traditionalChinese.locale)
            .environment(\.calendar, environment.fixedCalendar())
            .environment(\.timeZone, environment.fixedCalendar().timeZone)
            .environment(\.horizontalSizeClass, .compact)
            .environment(\.verticalSizeClass, .regular)
            .frame(width: 393, height: 852)

        // Then
        assertSnapshot(of: view, as: .image(drawHierarchyInKeyWindow: true))
    }

    // spectra-scenario: order-category-filter / Search in the picker narrows cells and keeps selections
    /// 驗證 iPad 類別選擇器搜尋不命中任何類別時，只剩「全部」列與沒有符合的類別空狀態列，畫面符合基準圖
    @Test
    func orderCategoryPickerSheet_搜尋無符合類別_符合基準圖() {
        // Given
        let picker = OrderCategoryPickerContent(
            selectedCategories: [],
            searchText: "無此類別",
            categoryGroups: [],
            hasUnappliedChanges: false,
            isDiscardConfirmationPresented: false
        )
        let viewState = OrderListViewState.makeSample(categoryPicker: picker)

        // When
        let view = OrderCategoryPickerSheet(
            host: OrderListStoreFactory.Handle(fixed: viewState).host,
            presentedPicker: picker,
            send: { _ in }
        )
            .environment(\.locale, AppLanguage.traditionalChinese.locale)
            .environment(\.calendar, environment.fixedCalendar())
            .environment(\.timeZone, environment.fixedCalendar().timeZone)
            .environment(\.horizontalSizeClass, .regular)
            .environment(\.verticalSizeClass, .regular)
            .frame(width: 540, height: 620)

        // Then
        assertSnapshot(of: view, as: .image(drawHierarchyInKeyWindow: true))
    }
}
