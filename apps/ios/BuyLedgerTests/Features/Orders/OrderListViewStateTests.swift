//
//  OrderListViewStateTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedCoreModel
import BuyLedgerSharedPresentation
import Foundation
import Testing

@testable import BuyLedger

/// `OrderListViewState` 的單元測試，狀態來自真的訂單清單 Store
///
/// - Note: 狀態沒有出現時以時間上限讓測試失敗
@Suite(.timeLimit(.hangLimit))
struct OrderListViewStateTests {

    // MARK: - Properties

    /// 2026-04-29 00:00 (台北)
    private let yesterdayStart = Date(timeIntervalSince1970: 1_777_392_000)

    /// 2026-04-30 00:00 (台北)
    private let todayStart = Date(timeIntervalSince1970: 1_777_478_400)

    // spectra-scenario: app-localization / An order near midnight is titled with the day it is grouped under
    /// 驗證訂單以台北時間的日期分組，午夜前一秒算昨天、午夜當下算今天，區段與訂單都由新到舊
    ///
    /// - Throws: 建立資料庫、寫入資料或關閉資料庫失敗時丟出錯誤
    @Test("訂單依台北時間的日期分組，由新到舊")
    func init_不同日期的訂單_依日期分組並由新到舊() async throws {
        // Given
        let orders = [
            LedgerOrder.fixture(id: "YESTERDAY", date: todayStart.addingTimeInterval(-1)),
            LedgerOrder.fixture(id: "TODAY", date: todayStart),
            LedgerOrder.fixture(id: "SAME-YEAR", date: Date(timeIntervalSince1970: 1_777_334_400)),
            LedgerOrder.fixture(id: "LAST-YEAR", date: Date(timeIntervalSince1970: 1_767_139_200)),
            LedgerOrder.fixture(id: "TODAY-LATE", date: todayStart.addingTimeInterval(50_000)),
        ]
        try await OrderListStoreTestSupport.withLoadedList(orders: orders) { handle, _ in
            // When
            let viewState = handle.host.viewState

            // Then
            let sameYearStart = Date(timeIntervalSince1970: 1_777_305_600)
            let otherYearStart = Date(timeIntervalSince1970: 1_767_110_400)
            #expect(viewState.timeZone == TimeZone(identifier: "Asia/Taipei"))
            #expect(
                viewState.sections.map(\.id) == [
                    todayStart,
                    yesterdayStart,
                    sameYearStart,
                    otherYearStart,
                ]
            )
            #expect(
                viewState.sections.map(\.title) == [
                    .today,
                    .yesterday,
                    .sameYear(sameYearStart),
                    .otherYear(otherYearStart),
                ]
            )
            #expect(
                viewState.sections.map { $0.items.map(\.id) } == [
                    ["TODAY-LATE", "TODAY"],
                    ["YESTERDAY"],
                    ["SAME-YEAR"],
                    ["LAST-YEAR"],
                ]
            )
            #expect(
                viewState.items.map(\.id)
                    == ["TODAY-LATE", "TODAY", "YESTERDAY", "SAME-YEAR", "LAST-YEAR"]
            )
            #expect(viewState.itemCount == 5)
        }
    }

    // spectra-scenario: order-row-summary / Status variant
    // spectra-scenario: order-row-summary / Item summary rendering
    /// 驗證訂單列的客戶、日期、商品摘要、類別、狀態、實際收款與獲利都對映，金額由字串換算成 `Decimal`
    ///
    /// - Throws: 建立資料庫、寫入資料或關閉資料庫失敗時丟出錯誤
    @Test("訂單列的每個欄位逐一對映")
    func init_有商品的訂單_欄位逐一對映() async throws {
        // Given
        let order = LedgerOrder.fixture(
            id: "O1",
            customer: LedgerCustomer(name: "陳美惠", initials: "MH", tier: .regular),
            status: .shipping,
            date: todayStart,
            items: [
                LedgerOrderItem(id: UUID(1), name: "香水", quantity: 1, unitPrice: 400),
                LedgerOrderItem(id: UUID(2), name: "針織外套", quantity: 2, unitPrice: 100),
            ],
            itemCost: .literal("600.25"),
            domesticShipping: 50,
            chargedAmount: .literal("1000.5"),
            categories: ["美妝", "服飾"]
        )
        try await OrderListStoreTestSupport.withLoadedList(orders: [order]) { handle, _ in
            // When
            let items = handle.host.viewState.items

            // Then
            #expect(
                items == [
                    OrderListItem(
                        id: "O1",
                        content: OrderRowContent(
                            customerName: "陳美惠",
                            date: todayStart,
                            itemSummary: "香水 x1\n針織外套 x2",
                            categories: ["美妝", "服飾"],
                            trailing: .statusAndProfit(
                                status: .shipping,
                                revenue: .literal("1000.5"),
                                profit: .literal("350.25")
                            )
                        ),
                        canMerge: true
                    ),
                ]
            )
        }
    }

    /// 驗證沒有商品的訂單沒有摘要、由訂單列顯示說明，已取消與已合併的訂單不列出合併
    ///
    /// - Throws: 建立資料庫、寫入資料或關閉資料庫失敗時丟出錯誤
    @Test("沒有商品時沒有摘要，已取消與已合併的訂單不能合併")
    func init_沒有商品與不能合併的訂單_沒有摘要並停用合併() async throws {
        // Given
        let orders = [
            LedgerOrder.fixture(id: "A", status: .confirmed, date: todayStart),
            LedgerOrder.fixture(id: "B", status: .cancelled, date: todayStart),
            LedgerOrder.fixture(id: "C", status: .merged, date: todayStart),
        ]
        try await OrderListStoreTestSupport.withLoadedList(orders: orders) { handle, _ in
            // When
            let items = handle.host.viewState.items

            // Then
            #expect(items.map(\.id) == ["A", "B", "C"])
            #expect(items.map(\.canMerge) == [true, false, false])
            #expect(items.map(\.content.itemSummary) == [nil, nil, nil])
        }
    }

    // spectra-scenario: order-batch-status-update / merged is not offered as a batch target
    /// 驗證狀態膠囊第一個是全部而且不列已取消，批次改狀態不列已合併，付款方式與類別入口來自訂單
    ///
    /// - Throws: 建立資料庫、寫入資料或關閉資料庫失敗時丟出錯誤
    @Test("狀態膠囊、批次狀態、付款方式與類別入口的選項")
    func init_讀到訂單_列出篩選與批次的選項() async throws {
        // Given
        let orders = [
            LedgerOrder.fixture(id: "A", categories: ["美妝"], paymentMethod: "Cash"),
            LedgerOrder.fixture(id: "B", paymentMethod: "Bank"),
        ]
        try await OrderListStoreTestSupport.withLoadedList(orders: orders) { handle, _ in
            // When
            let viewState = handle.host.viewState

            // Then
            #expect(
                viewState.statusFilterOptions == [
                    .all,
                    .status(.quoting),
                    .status(.confirmed),
                    .status(.purchased),
                    .status(.shipping),
                    .status(.partiallyArrived),
                    .status(.arrived),
                    .status(.delivered),
                    .status(.pickedUp),
                    .status(.merged),
                ]
            )
            #expect(
                viewState.batchTargetStatuses == [
                    .quoting,
                    .confirmed,
                    .purchased,
                    .shipping,
                    .partiallyArrived,
                    .arrived,
                    .delivered,
                    .pickedUp,
                    .cancelled,
                ]
            )
            #expect(viewState.availablePaymentMethods == ["Bank", "Cash"])
            #expect(viewState.hasAvailableCategories)
            #expect(viewState.hasOrders)
        }
    }

    // spectra-scenario: order-category-filter / Category filter is hidden when no categories are available on iPadOS
    /// 驗證帳本沒有訂單時是空的清單，不顯示類別入口，也不能進入多選
    ///
    /// - Throws: 建立或關閉資料庫失敗時丟出錯誤
    @Test("沒有訂單時清單是空的，也沒有類別入口")
    func init_沒有訂單_沒有區段與類別入口() async throws {
        // Given
        try await OrderListStoreTestSupport.withLoadedList(orders: []) { handle, _ in
            // When
            let viewState = handle.host.viewState

            // Then
            #expect(viewState.sections.isEmpty)
            #expect(viewState.itemCount == 0)
            #expect(!viewState.hasOrders)
            #expect(!viewState.hasAvailableCategories)
            #expect(viewState.availablePaymentMethods.isEmpty)
            #expect(viewState.selectedCategories.isEmpty)
        }
    }

    /// 驗證搜尋、狀態、日期與付款方式改變後，畫面顯示目前的條件，只列出符合的訂單
    ///
    /// - Throws: 建立資料庫、寫入資料或關閉資料庫失敗時丟出錯誤
    @Test("篩選改變後顯示目前的條件與符合的訂單")
    func send_改變篩選_顯示條件與符合的訂單() async throws {
        // Given
        let customer = LedgerCustomer(name: "陳美惠", initials: "MH", tier: .regular)
        let orders = [
            LedgerOrder.fixture(
                id: "MATCH",
                customer: customer,
                status: .purchased,
                date: todayStart,
                paymentMethod: "Cash"
            ),
            LedgerOrder.fixture(
                id: "OTHER-METHOD",
                customer: customer,
                status: .purchased,
                date: todayStart,
                paymentMethod: "Bank"
            ),
            LedgerOrder.fixture(id: "OTHER-CUSTOMER", status: .purchased, date: todayStart),
        ]
        try await OrderListStoreTestSupport.withLoadedList(orders: orders) { handle, _ in
            // When
            handle.host.send(OrderListIntent.SearchTextChanged(text: "美惠"))
            handle.host.send(OrderListIntent.StatusFilterSelected(status: .PURCHASED))
            handle.host.send(OrderListIntent.DatePeriodSelected(period: .THIS_MONTH))
            handle.host.send(OrderListIntent.PaymentMethodSelected(paymentMethod: "Cash"))

            // Then
            let viewState = handle.host.viewState
            #expect(viewState.searchText == "美惠")
            #expect(viewState.statusFilter == .status(.purchased))
            #expect(viewState.datePeriod == .thisMonth)
            #expect(viewState.selectedPaymentMethod == "Cash")
            #expect(viewState.hasActiveFilters)
            #expect(viewState.items.map(\.id) == ["MATCH"])
        }
    }

    /// 驗證篩掉的訂單再出現時，區段與列的內容和第一次相同
    ///
    /// - Throws: 建立資料庫、寫入資料或關閉資料庫失敗時丟出錯誤
    @Test("搜尋後清空時還原全部的訂單")
    func send_搜尋後清空_區段與列的內容不變() async throws {
        // Given
        let orders = [
            LedgerOrder.fixture(id: "KEEP", date: todayStart),
            LedgerOrder.fixture(id: "HIDE", date: yesterdayStart),
        ]
        try await OrderListStoreTestSupport.withLoadedList(orders: orders) { handle, _ in
            let initial = handle.host.viewState

            // When
            handle.host.send(OrderListIntent.SearchTextChanged(text: "keep"))
            let filtered = handle.host.viewState
            handle.host.send(OrderListIntent.SearchTextChanged(text: ""))

            // Then
            #expect(filtered.items.map(\.id) == ["KEEP"])
            #expect(handle.host.viewState.items.map(\.id) == ["KEEP", "HIDE"])
            #expect(handle.host.viewState.sections == initial.sections)
        }
    }

    // spectra-scenario: order-category-assignment / Cascade rename inside a multi-category order
    /// 驗證訂單在別處存檔後，清單顯示新的內容，不沿用之前對映的列
    ///
    /// - Throws: 建立資料庫、寫入資料或關閉資料庫失敗時丟出錯誤
    @Test("訂單改變後顯示新的內容")
    func observe_訂單改變_顯示新的內容() async throws {
        // Given
        let order = LedgerOrder.fixture(id: "O1", date: todayStart, chargedAmount: 100)
        let edited = LedgerOrder.fixture(id: "O1", date: todayStart, chargedAmount: 250)
        try await OrderListStoreTestSupport.withLoadedList(orders: [order]) { handle, access in
            // When
            try await access.putOrder(edited)
            await handle.host.waitUntil {
                $0.items.first?.content.trailing
                    == .statusAndProfit(status: .confirmed, revenue: 250, profit: 250)
            }

            // Then
            #expect(handle.host.viewState.items.map(\.id) == ["O1"])
        }
    }

    // spectra-scenario: order-batch-status-update / Enter multi-select and toggle selection
    // spectra-scenario: order-batch-status-update / Exiting clears selection
    /// 驗證多選模式的勾選、全選與離開後清空都反映在畫面的值
    ///
    /// - Throws: 建立資料庫、寫入資料或關閉資料庫失敗時丟出錯誤
    @Test("多選模式的勾選、全選與離開")
    func send_多選操作_顯示勾選的訂單() async throws {
        // Given
        let orders = ["A", "B", "C"].map { LedgerOrder.fixture(id: $0, date: todayStart) }
        try await OrderListStoreTestSupport.withLoadedList(orders: orders) { handle, _ in
            // When
            handle.host.send(OrderListIntent.SelectionModeToggled.shared)
            handle.host.send(OrderListIntent.OrderSelectionToggled(orderId: "A"))
            handle.host.send(OrderListIntent.OrderSelectionToggled(orderId: "C"))
            let partial = handle.host.viewState
            handle.host.send(OrderListIntent.SelectAllTapped.shared)
            let full = handle.host.viewState
            handle.host.send(OrderListIntent.SelectionModeToggled.shared)

            // Then
            #expect(partial.isSelecting)
            #expect(partial.selectedOrderIDs == ["A", "C"])
            #expect(!partial.isAllSelected)
            #expect(full.selectedOrderIDs == ["A", "B", "C"])
            #expect(full.isAllSelected)
            #expect(!handle.host.viewState.isSelecting)
            #expect(handle.host.viewState.selectedOrderIDs.isEmpty)
            #expect(!handle.host.viewState.isAllSelected)
        }
    }

    // spectra-scenario: order-category-filter / Categories are grouped by ongoing campaigns
    // spectra-scenario: order-category-filter / Default expansion when opening
    /// 驗證篩選面板開啟時帶入清單的條件，類別依開團分組，進行中展開、已收單收合
    ///
    /// - Throws: 建立資料庫、寫入資料或關閉資料庫失敗時丟出錯誤
    @Test("篩選面板帶入清單的條件與類別分組")
    func send_開啟篩選面板_帶入條件與類別分組() async throws {
        try await withCategorizedOrders { handle in
            // Given
            handle.host.send(OrderListIntent.DatePeriodSelected(period: .THIS_MONTH))

            // When
            handle.host.send(OrderListIntent.FilterSheetTapped.shared)

            // Then
            #expect(
                handle.host.viewState.filterSheet == OrderFilterSheetContent(
                    datePeriod: .thisMonth,
                    selectedCategories: [],
                    selectedPaymentMethod: nil,
                    searchText: "",
                    categoryGroups: [
                        OrderCategoryGroups.Display(
                            kind: .ongoing,
                            visibleCategories: ["beauty"],
                            displayedCount: 1,
                            selectedCount: 0,
                            isExpanded: true
                        ),
                        OrderCategoryGroups.Display(
                            kind: .closed,
                            visibleCategories: [],
                            displayedCount: 2,
                            selectedCount: 0,
                            isExpanded: false
                        ),
                    ],
                    hasActiveFilters: true,
                    hasUnappliedChanges: false,
                    isDiscardConfirmationPresented: false
                )
            )
            #expect(handle.host.viewState.categoryPicker == nil)
        }
    }

    /// 驗證面板的暫存內容、搜尋、未套用的修改與捨棄確認都對映，還沒套用時清單的條件不變
    ///
    /// - Throws: 建立資料庫、寫入資料或關閉資料庫失敗時丟出錯誤
    @Test("篩選面板的暫存內容、搜尋與捨棄確認")
    func send_修改面板後取消_顯示暫存內容與捨棄確認() async throws {
        try await withCategorizedOrders { handle in
            // Given
            handle.host.send(OrderListIntent.FilterSheetTapped.shared)

            // When
            handle.host.send(OrderListIntent.SheetDatePeriodSelected(period: .LAST_MONTH))
            handle.host.send(OrderListIntent.SheetPaymentMethodSelected(paymentMethod: "Cash"))
            handle.host.send(OrderListIntent.SheetCategoryToggled(category: "snacks"))
            handle.host.send(OrderListIntent.SheetSearchChanged(text: "boo"))
            handle.host.send(OrderListIntent.SheetCancelTapped.shared)

            // Then
            #expect(
                handle.host.viewState.filterSheet == OrderFilterSheetContent(
                    datePeriod: .lastMonth,
                    selectedCategories: ["snacks"],
                    selectedPaymentMethod: "Cash",
                    searchText: "boo",
                    categoryGroups: [
                        OrderCategoryGroups.Display(
                            kind: .closed,
                            visibleCategories: ["books"],
                            displayedCount: 1,
                            selectedCount: 1,
                            isExpanded: true
                        ),
                    ],
                    hasActiveFilters: true,
                    hasUnappliedChanges: true,
                    isDiscardConfirmationPresented: true
                )
            )
            #expect(handle.host.viewState.datePeriod == .all)
            #expect(handle.host.viewState.selectedCategories.isEmpty)
            #expect(handle.host.viewState.selectedPaymentMethod == nil)
        }
    }

    /// 驗證類別選擇器的暫存類別、搜尋、分組與捨棄確認都對映，按下完成後才改變清單的類別
    ///
    /// - Throws: 建立資料庫、寫入資料或關閉資料庫失敗時丟出錯誤
    @Test("類別選擇器的暫存內容，按下完成才套用")
    func send_類別選擇器_顯示暫存內容並在完成時套用() async throws {
        try await withCategorizedOrders { handle in
            // Given
            handle.host.send(OrderListIntent.CategoryPickerTapped.shared)

            // When
            handle.host.send(OrderListIntent.PickerCategoryToggled(category: "books"))
            handle.host.send(OrderListIntent.PickerSearchChanged(text: "b"))
            handle.host.send(OrderListIntent.PickerCancelTapped.shared)
            let picker = handle.host.viewState.categoryPicker
            let categoriesBeforeDone = handle.host.viewState.selectedCategories
            handle.host.send(OrderListIntent.PickerDoneTapped.shared)

            // Then
            #expect(
                picker == OrderCategoryPickerContent(
                    selectedCategories: ["books"],
                    searchText: "b",
                    categoryGroups: [
                        OrderCategoryGroups.Display(
                            kind: .ongoing,
                            visibleCategories: ["beauty"],
                            displayedCount: 1,
                            selectedCount: 0,
                            isExpanded: true
                        ),
                        OrderCategoryGroups.Display(
                            kind: .closed,
                            visibleCategories: ["books"],
                            displayedCount: 1,
                            selectedCount: 1,
                            isExpanded: true
                        ),
                    ],
                    hasUnappliedChanges: true,
                    isDiscardConfirmationPresented: true
                )
            )
            #expect(categoriesBeforeDone.isEmpty)
            #expect(handle.host.viewState.categoryPicker == nil)
            #expect(handle.host.viewState.selectedCategories == ["books"])
        }
    }

    /// 驗證詢問刪除時帶入訂單編號與客戶姓名，放棄後清空
    ///
    /// - Throws: 建立資料庫、寫入資料或關閉資料庫失敗時丟出錯誤
    @Test("詢問刪除時帶入訂單編號與客戶姓名")
    func send_刪除訂單_詢問後可以放棄() async throws {
        // Given
        let order = LedgerOrder.fixture(
            id: "O1",
            customer: LedgerCustomer(name: "陳美惠", initials: "MH", tier: .regular),
            date: todayStart
        )
        try await OrderListStoreTestSupport.withLoadedList(orders: [order]) { handle, _ in
            // When
            handle.host.send(OrderListIntent.DeleteOrderTapped(orderId: "O1"))
            let confirmation = handle.host.viewState.deleteConfirmation
            handle.host.send(OrderListIntent.DeleteCancelled.shared)

            // Then
            #expect(
                confirmation == OrderListDeleteConfirmation(orderID: "O1", customerName: "陳美惠")
            )
            #expect(handle.host.viewState.deleteConfirmation == nil)
        }
    }

    /// 驗證不能手動改成已合併時顯示通知，關閉後清空
    ///
    /// - Throws: 建立資料庫、寫入資料或關閉資料庫失敗時丟出錯誤
    @Test("手動改成已合併時顯示通知")
    func send_手動改成已合併_顯示通知後可以關閉() async throws {
        // Given
        let order = LedgerOrder.fixture(id: "O1", date: todayStart)
        try await OrderListStoreTestSupport.withLoadedList(orders: [order]) { handle, _ in
            // When
            handle.host.send(OrderListIntent.StatusChangeRequested(orderId: "O1", status: .MERGED))
            let notice = handle.host.viewState.notice
            handle.host.send(OrderListIntent.NoticeDismissed.shared)

            // Then
            #expect(notice == .mergedStatusRejected)
            #expect(handle.host.viewState.notice == nil)
        }
    }

    // spectra-scenario: ai-order-summary / Activate with AI summary disabled
    /// 驗證 AI 摘要還沒啟用時顯示提示而不送出摘要的要求，關閉後清除
    ///
    /// - Throws: 建立資料庫、寫入資料或關閉資料庫失敗時丟出錯誤
    @Test("AI 摘要沒有啟用時顯示提示")
    func send_AI摘要沒有啟用_顯示提示() async throws {
        // Given
        let order = LedgerOrder.fixture(id: "O1", date: todayStart)
        try await OrderListStoreTestSupport.withLoadedList(orders: [order]) { handle, _ in
            // When
            handle.host.send(OrderListIntent.AiSummaryTapped.shared)
            await handle.host.waitUntil { $0.isAISummaryDisabledAlertPresented }
            let outputs = handle.host.takeOutputs()
            handle.host.send(OrderListIntent.AiSummaryAlertDismissed.shared)

            // Then
            #expect(outputs.isEmpty)
            #expect(!handle.host.viewState.isAISummaryDisabledAlertPresented)
        }
    }
}

// MARK: - Nested Types

private extension OrderListViewStateTests {

    /// 送給共用 Store 的意圖
    typealias OrderListIntent = SharedPresentation.orderlist.OrderListIntent
}

// MARK: - Private Method

private extension OrderListViewStateTests {

    /// 以三個類別的訂單執行測試：`beauty` 屬於進行中的開團，`books` 與 `snacks` 已收單
    ///
    /// - Parameter body: 使用讀完訂單的清單
    /// - Throws: 建立資料庫、寫入資料、`body` 或關閉資料庫失敗時丟出錯誤
    func withCategorizedOrders(
        _ body: @MainActor (OrderListStoreFactory.Handle) async throws -> Void
    ) async throws {
        let campaigns = [
            Campaign.fixture(id: "ONGOING", name: "四月韓國團", status: .ongoing),
            Campaign.fixture(id: "CLOSED", name: "三月日本團", status: .closed),
        ]
        let orders = [
            LedgerOrder.fixture(
                id: "A",
                date: todayStart,
                categories: ["beauty"],
                paymentMethod: "Cash",
                campaignNames: ["四月韓國團"]
            ),
            LedgerOrder.fixture(
                id: "B",
                date: todayStart,
                categories: ["books", "snacks"],
                paymentMethod: "Cash",
                campaignNames: ["三月日本團"]
            ),
        ]
        try await OrderListStoreTestSupport.withLoadedList(
            orders: orders,
            campaigns: campaigns
        ) { handle, _ in
            try await body(handle)
        }
    }
}
