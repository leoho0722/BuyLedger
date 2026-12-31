//
//  OrderListViewStateDisplayTextTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import Foundation
import Testing

@testable import BuyLedger

/// `OrderListViewState` 顯示文字的單元測試，涵蓋標題、篩選摘要、篩選按鈕與提示的內文
struct OrderListViewStateDisplayTextTests {

    /// 驗證清單標題依多選狀態變化，並依 App 語言顯示
    ///
    /// - Parameter scenario: 多選狀態、App 語言與預期標題
    @Test("清單標題依多選狀態變化", arguments: NavigationTitleScenario.all)
    func navigationTitle_各種多選狀態_依語言顯示(scenario: NavigationTitleScenario) {
        // Given
        let viewState = OrderListViewState.makeSample(
            isSelecting: scenario.isSelecting,
            selectedOrderIDs: scenario.selectedOrderIDs
        )

        // When
        let title = viewState.navigationTitle

        // Then
        #expect(title.key == scenario.expectedKey)
        #expect(scenario.language.resolve(title) == scenario.expectedTitle)
    }

    // spectra-scenario: order-filter-sheet / Trigger label summarizes the active filters
    /// 驗證摘要依日期、類別、付款方式的順序連接，固定詞依語言翻譯，主檔原文與空白原樣保留
    ///
    /// - Parameter scenario: 已套用的條件、App 語言與逐字的摘要
    @Test("篩選摘要翻譯固定詞並保留主檔原文", arguments: FilterSummaryScenario.all)
    func filterSummary_各種條件_翻譯固定詞並保留原文(scenario: FilterSummaryScenario) {
        // Given
        let viewState = OrderListViewState.makeSample(
            datePeriod: scenario.datePeriod,
            selectedCategories: scenario.categories,
            selectedPaymentMethod: scenario.paymentMethod
        )

        // When
        let summary = viewState.filterSummary(language: scenario.language)

        // Then
        #expect(summary == scenario.expectedSummary)
    }

    /// 驗證整合篩選按鈕在摘要前加上「篩選」與該語言的冒號，摘要內容原樣保留
    ///
    /// - Parameter scenario: 已套用的條件、App 語言與逐字的標題
    @Test(
        "整合篩選按鈕使用各語言的冒號",
        arguments: [
            UnifiedTitleScenario(
                hasFilters: false,
                language: .traditionalChinese,
                expectedTitle: "篩選：全部"
            ),
            UnifiedTitleScenario(
                hasFilters: true,
                language: .traditionalChinese,
                expectedTitle: "篩選：本月 · 美妝 · 現金"
            ),
            UnifiedTitleScenario(
                hasFilters: false,
                language: .english,
                expectedTitle: "Filter: All"
            ),
            UnifiedTitleScenario(
                hasFilters: true,
                language: .english,
                expectedTitle: "Filter: This Month · 美妝 · 現金"
            ),
        ]
    )
    func unifiedFilterTitle_各種條件_使用各語言的冒號(scenario: UnifiedTitleScenario) {
        // Given
        let viewState = scenario.hasFilters
            ? OrderListViewState.makeSample(
                datePeriod: .thisMonth,
                selectedCategories: ["美妝"],
                selectedPaymentMethod: "現金"
            )
            : OrderListViewState.makeSample()

        // When
        let title = viewState.unifiedFilterTitle(language: scenario.language)

        // Then
        #expect(title.key == "orders.filter.label.filterSummary")
        #expect(scenario.language.resolve(title) == scenario.expectedTitle)
    }

    // spectra-scenario: order-category-filter / Trigger label reflects the committed selection on iPadOS
    // spectra-scenario: order-category-filter / Trigger label reflects the committed selection on iPadOS / trigger labels under different selections
    // spectra-scenario: order-category-filter / Tapping the all row and done clears the filter
    /// 驗證類別按鈕依語言與選取的項數顯示全部、單一名稱或項數
    ///
    /// - Parameter scenario: 已套用的類別、App 語言與預期標題
    @Test("類別按鈕顯示全部、單一名稱或項數", arguments: CategoryTitleScenario.all)
    func categoryFilterTitle_各種選取項數_顯示對應標題(scenario: CategoryTitleScenario) {
        // Given
        let viewState = OrderListViewState.makeSample(selectedCategories: scenario.categories)

        // When
        let title = viewState.categoryFilterTitle(language: scenario.language)

        // Then
        #expect(title.key == scenario.expectedKey)
        #expect(scenario.language.resolve(title) == scenario.expectedTitle)
    }

    /// 驗證付款方式按鈕依語言顯示全部或名稱，名稱和 catalog key 相同時保留原文
    ///
    /// - Parameter scenario: 已套用的付款方式、App 語言與預期標題
    @Test(
        "付款方式按鈕顯示全部或名稱",
        arguments: [
            PaymentMethodTitleScenario(
                paymentMethod: nil,
                language: .traditionalChinese,
                expectedTitle: "付款方式：全部"
            ),
            PaymentMethodTitleScenario(
                paymentMethod: "信用卡",
                language: .traditionalChinese,
                expectedTitle: "付款方式：信用卡"
            ),
            PaymentMethodTitleScenario(
                paymentMethod: nil,
                language: .english,
                expectedTitle: "Payment Method: All"
            ),
            PaymentMethodTitleScenario(
                paymentMethod: "common.action.label.all",
                language: .english,
                expectedTitle: "Payment Method: common.action.label.all"
            ),
        ]
    )
    func paymentMethodFilterTitle_各種付款方式_顯示對應標題(scenario: PaymentMethodTitleScenario) {
        // Given
        let viewState = OrderListViewState.makeSample(
            selectedPaymentMethod: scenario.paymentMethod
        )

        // When
        let title = viewState.paymentMethodFilterTitle(language: scenario.language)

        // Then
        #expect(title.key == "orders.filter.label.paymentMethodFormat")
        #expect(scenario.language.resolve(title) == scenario.expectedTitle)
    }

    /// 驗證通知與刪除確認的內文取自目前的提示，沒有提示時沒有內文
    ///
    /// - Throws: 有提示卻沒有內文時由 `#require` 丟出
    @Test("通知與刪除確認的內文取自目前的提示")
    func message_有無提示_取自目前的提示() throws {
        // Given
        let language = AppLanguage.traditionalChinese
        let idle = OrderListViewState.makeSample()
        let presenting = OrderListViewState.makeSample(
            deleteConfirmation: OrderListDeleteConfirmation(orderID: "O1", customerName: "陳美惠"),
            notice: .deleteFailed
        )

        // When
        let noticeMessage = try #require(presenting.noticeMessage)
        let deletionMessage = try #require(presenting.deleteConfirmationMessage)

        // Then
        #expect(language.resolve(noticeMessage) == "訂單刪除失敗，請稍後再試。")
        #expect(language.resolve(deletionMessage) == "刪除「陳美惠」的這筆訂單後無法復原。")
        #expect(idle.noticeMessage == nil)
        #expect(idle.deleteConfirmationMessage == nil)
    }
}

// MARK: - Nested Types

extension OrderListViewStateDisplayTextTests {

    /// 清單標題的情境
    struct NavigationTitleScenario: Sendable {

        /// 是否在多選模式
        let isSelecting: Bool

        /// 勾選的訂單編號
        let selectedOrderIDs: Set<LedgerOrder.ID>

        /// App 語言
        let language: AppLanguage

        /// 標題使用的 catalog key
        let expectedKey: String

        /// 逐字的標題
        let expectedTitle: String
    }

    /// 篩選摘要的情境
    struct FilterSummaryScenario: Sendable {

        /// 已套用的日期區間
        let datePeriod: OrderDatePeriod

        /// 已套用的類別；空集合代表全部
        let categories: Set<String>

        /// 已套用的付款方式；`nil` 代表全部
        let paymentMethod: String?

        /// App 語言
        let language: AppLanguage

        /// 逐字的摘要
        let expectedSummary: String
    }

    /// 整合篩選按鈕標題的情境
    struct UnifiedTitleScenario: Sendable {

        /// 是否已套用本月、美妝與現金；否則沒有任何條件
        let hasFilters: Bool

        /// App 語言
        let language: AppLanguage

        /// 逐字的標題
        let expectedTitle: String
    }

    /// 類別按鈕標題的情境
    struct CategoryTitleScenario: Sendable {

        /// 已套用的類別
        let categories: Set<String>

        /// App 語言
        let language: AppLanguage

        /// 標題使用的 catalog key
        let expectedKey: String

        /// 逐字的標題
        let expectedTitle: String
    }

    /// 付款方式按鈕標題的情境
    struct PaymentMethodTitleScenario: Sendable {

        /// 已套用的付款方式；`nil` 代表全部
        let paymentMethod: String?

        /// App 語言
        let language: AppLanguage

        /// 逐字的標題
        let expectedTitle: String
    }
}

// MARK: - Computed Properties

extension OrderListViewStateDisplayTextTests.NavigationTitleScenario {

    /// 三種多選狀態在兩種語言的標題
    static var all: [Self] {
        [
            Self(
                isSelecting: false,
                selectedOrderIDs: [],
                language: .traditionalChinese,
                expectedKey: "orders.list.title",
                expectedTitle: "訂單"
            ),
            Self(
                isSelecting: false,
                selectedOrderIDs: [],
                language: .english,
                expectedKey: "orders.list.title",
                expectedTitle: "Orders"
            ),
            Self(
                isSelecting: true,
                selectedOrderIDs: [],
                language: .traditionalChinese,
                expectedKey: "orders.edit.label.selectOrders",
                expectedTitle: "選擇訂單"
            ),
            Self(
                isSelecting: true,
                selectedOrderIDs: [],
                language: .english,
                expectedKey: "orders.edit.label.selectOrders",
                expectedTitle: "Select Orders"
            ),
            Self(
                isSelecting: true,
                selectedOrderIDs: ["O1", "O2"],
                language: .traditionalChinese,
                expectedKey: "orders.batch.message.selectedCount",
                expectedTitle: "已選 2 筆"
            ),
            Self(
                isSelecting: true,
                selectedOrderIDs: ["O1", "O2"],
                language: .english,
                expectedKey: "orders.batch.message.selectedCount",
                expectedTitle: "2 Selected"
            ),
        ]
    }
}

extension OrderListViewStateDisplayTextTests.FilterSummaryScenario {

    /// 各種條件的摘要，包含名稱是空字串、和固定詞相同或帶有分隔符號
    static var all: [Self] {
        makeSingleConditions() + makeCombinedConditions() + makeVerbatimNames()
    }
}

extension OrderListViewStateDisplayTextTests.CategoryTitleScenario {

    /// 沒有選取、一項、兩項與三項在兩種語言的標題
    static var all: [Self] {
        [
            Self(
                categories: [],
                language: .traditionalChinese,
                expectedKey: "orders.filter.label.categoryFormat",
                expectedTitle: "類別：全部"
            ),
            Self(
                categories: ["beauty"],
                language: .traditionalChinese,
                expectedKey: "orders.filter.label.categoryFormat",
                expectedTitle: "類別：beauty"
            ),
            Self(
                categories: ["beauty", "snacks"],
                language: .traditionalChinese,
                expectedKey: "orders.filter.label.categoryCountFormat",
                expectedTitle: "類別：2 項"
            ),
            Self(
                categories: ["beauty", "snacks", "books"],
                language: .traditionalChinese,
                expectedKey: "orders.filter.label.categoryCountFormat",
                expectedTitle: "類別：3 項"
            ),
            Self(
                categories: [],
                language: .english,
                expectedKey: "orders.filter.label.categoryFormat",
                expectedTitle: "Category: All"
            ),
            Self(
                categories: ["beauty"],
                language: .english,
                expectedKey: "orders.filter.label.categoryFormat",
                expectedTitle: "Category: beauty"
            ),
            Self(
                categories: ["beauty", "snacks"],
                language: .english,
                expectedKey: "orders.filter.label.categoryCountFormat",
                expectedTitle: "Categories: 2"
            ),
            Self(
                categories: ["beauty", "snacks", "books"],
                language: .english,
                expectedKey: "orders.filter.label.categoryCountFormat",
                expectedTitle: "Categories: 3"
            ),
        ]
    }
}

// MARK: - Private Method

private extension OrderListViewStateDisplayTextTests.FilterSummaryScenario {

    /// 建立只套用一項條件或都沒有套用的情境
    ///
    /// - Returns: 兩種語言的情境
    static func makeSingleConditions() -> [Self] {
        [
            make(language: .traditionalChinese, expected: "全部"),
            make(language: .english, expected: "All"),
            make(language: .traditionalChinese, expected: "本週", datePeriod: .thisWeek),
            make(language: .english, expected: "This Week", datePeriod: .thisWeek),
            make(language: .english, expected: "This Month", datePeriod: .thisMonth),
            make(language: .english, expected: "Last Month", datePeriod: .lastMonth),
            make(language: .english, expected: "美妝", categories: ["美妝"]),
            make(language: .english, expected: "信用卡", paymentMethod: "信用卡"),
        ]
    }

    /// 建立套用多項條件，或選取兩個以上的類別的情境
    ///
    /// - Returns: 兩種語言的情境
    static func makeCombinedConditions() -> [Self] {
        [
            make(
                language: .english,
                expected: "美妝 · 信用卡",
                categories: ["美妝"],
                paymentMethod: "信用卡"
            ),
            make(
                language: .traditionalChinese,
                expected: "本月 · 美妝 · 信用卡",
                datePeriod: .thisMonth,
                categories: ["美妝"],
                paymentMethod: "信用卡"
            ),
            make(
                language: .english,
                expected: "This Month · 美妝 · 信用卡",
                datePeriod: .thisMonth,
                categories: ["美妝"],
                paymentMethod: "信用卡"
            ),
            make(
                language: .traditionalChinese,
                expected: "上月 · 3C · 信用卡",
                datePeriod: .lastMonth,
                categories: ["3C"],
                paymentMethod: "信用卡"
            ),
            make(
                language: .traditionalChinese,
                expected: "本月 · 2 項類別",
                datePeriod: .thisMonth,
                categories: ["美妝", "書籍"]
            ),
            make(
                language: .english,
                expected: "This Month · 2 Categories",
                datePeriod: .thisMonth,
                categories: ["美妝", "書籍"]
            ),
            make(
                language: .traditionalChinese,
                expected: "本月 · 3 項類別",
                datePeriod: .thisMonth,
                categories: ["美妝", "書籍", "3C"]
            ),
            make(
                language: .english,
                expected: "This Month · 3 Categories",
                datePeriod: .thisMonth,
                categories: ["美妝", "書籍", "3C"]
            ),
        ]
    }

    /// 建立主檔名稱原樣保留的情境
    ///
    /// - Returns: 名稱和介面文字相同、空白或含分隔符號的情境
    static func makeVerbatimNames() -> [Self] {
        [
            make(
                language: .english,
                expected: "全部 · 本月",
                categories: ["全部"],
                paymentMethod: "本月"
            ),
            make(language: .english, expected: "", categories: [""]),
            make(
                language: .traditionalChinese,
                expected: " · 現金",
                categories: [""],
                paymentMethod: "現金"
            ),
            make(
                language: .traditionalChinese,
                expected: "本週 ·  · ",
                datePeriod: .thisWeek,
                categories: [""],
                paymentMethod: ""
            ),
            make(
                language: .english,
                expected: "  美妝 \n · Card · Visa",
                categories: ["  美妝 \n"],
                paymentMethod: "Card · Visa"
            ),
        ]
    }

    /// 建立一個情境，沒有指定的條件是全部
    ///
    /// - Parameters:
    ///   - language: App 語言
    ///   - expected: 逐字的摘要
    ///   - datePeriod: 已套用的日期區間
    ///   - categories: 已套用的類別
    ///   - paymentMethod: 已套用的付款方式
    /// - Returns: 篩選摘要的情境
    static func make(
        language: AppLanguage,
        expected: String,
        datePeriod: OrderDatePeriod = .all,
        categories: Set<String> = [],
        paymentMethod: String? = nil
    ) -> Self {
        Self(
            datePeriod: datePeriod,
            categories: categories,
            paymentMethod: paymentMethod,
            language: language,
            expectedSummary: expected
        )
    }
}
