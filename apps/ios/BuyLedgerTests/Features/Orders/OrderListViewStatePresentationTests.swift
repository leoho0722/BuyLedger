//
//  OrderListViewStatePresentationTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import Foundation
import Testing

@testable import BuyLedger

/// `OrderListViewState` 的單元測試，涵蓋由欄位推導的呈現狀態、焦點與訂單是否列出
struct OrderListViewStatePresentationTests {

    /// 驗證面板、選擇器、刪除確認、通知與 AI 摘要提示任一個存在時算正在呈現，都沒有時不算
    ///
    /// - Parameter scenario: 清單的值與預期結果
    @Test("任一個面板或提示存在時算正在呈現", arguments: ModalScenario.all)
    func isPresentingModal_各種面板與提示_判斷是否正在呈現(scenario: ModalScenario) {
        // Given
        let viewState = scenario.viewState

        // When
        let isPresentingModal = viewState.isPresentingModal

        // Then
        #expect(isPresentingModal == scenario.isPresenting)
    }

    /// 驗證面板還開啟時搜尋欄保持聚焦，詢問是否捨棄時也一樣；面板關閉後才收起鍵盤
    ///
    /// - Parameter scenario: 改變後的清單、目前聚焦的欄位與預期結果
    @Test("面板關閉後搜尋欄不再聚焦", arguments: FocusScenario.all)
    func resolvedFocus_面板開啟或關閉_決定是否保持聚焦(scenario: FocusScenario) {
        // Given
        let previous = OrderListViewState.makeSample()

        // When
        let focus = scenario.viewState.resolvedFocus(from: previous, current: scenario.current)

        // Then
        #expect(focus == scenario.expected)
    }

    // spectra-scenario: order-category-filter / Toggling cells and tapping done commits the pending set
    /// 驗證類別與付款方式各自有沒有套用
    @Test("類別與付款方式各自判斷有沒有套用")
    func hasFilter_各種條件_各自判斷有沒有套用() {
        // Given
        let viewStates = [
            OrderListViewState.makeSample(),
            OrderListViewState.makeSample(selectedCategories: ["美妝"]),
            OrderListViewState.makeSample(selectedPaymentMethod: "信用卡"),
        ]

        // When
        let hasCategoryFilter = viewStates.map(\.hasCategoryFilter)
        let hasPaymentMethodFilter = viewStates.map(\.hasPaymentMethodFilter)

        // Then
        #expect(hasCategoryFilter == [false, true, false])
        #expect(hasPaymentMethodFilter == [false, false, true])
    }

    /// 驗證訂單列在任一個日期區段時算列出，不在清單中時不算
    @Test("訂單列在任一個日期區段時算列出")
    func containsOrder_列出與沒有列出的訂單_回傳對應結果() {
        // Given
        let viewState = OrderListViewState.makeSample(orders: [
            LedgerOrder.fixture(id: "NEW", date: TestEnvironment().fixedNow),
            LedgerOrder.fixture(id: "OLD", date: Date(timeIntervalSince1970: 0)),
        ])

        // When
        let results = ["NEW", "OLD", "MISSING"].map { viewState.containsOrder(id: $0) }

        // Then
        #expect(viewState.sections.count == 2)
        #expect(results == [true, true, false])
    }
}

// MARK: - Nested Types

extension OrderListViewStatePresentationTests {

    /// 一種面板或提示的情境
    struct ModalScenario: Sendable {

        /// 清單的值
        let viewState: OrderListViewState

        /// 是否算正在呈現
        let isPresenting: Bool
    }

    /// 一種焦點的情境
    struct FocusScenario: Sendable {

        /// 改變後的清單
        let viewState: OrderListViewState

        /// 目前聚焦的欄位
        let current: OrderListViewState.FocusedField?

        /// 應該聚焦的欄位
        let expected: OrderListViewState.FocusedField?
    }
}

// MARK: - Init

private extension OrderFilterSheetContent {

    /// 建立沒有任何條件的面板
    ///
    /// - Parameter isDiscardConfirmationPresented: 是否正在詢問要不要捨棄修改；詢問時代表有修改還沒套用
    init(isDiscardConfirmationPresented: Bool) {
        self.init(
            datePeriod: .all,
            selectedCategories: [],
            selectedPaymentMethod: nil,
            searchText: "",
            categoryGroups: [],
            hasActiveFilters: false,
            hasUnappliedChanges: isDiscardConfirmationPresented,
            isDiscardConfirmationPresented: isDiscardConfirmationPresented
        )
    }
}

private extension OrderCategoryPickerContent {

    /// 建立剛開啟、沒有任何類別的選擇器
    init() {
        self.init(
            selectedCategories: [],
            searchText: "",
            categoryGroups: [],
            hasUnappliedChanges: false,
            isDiscardConfirmationPresented: false
        )
    }
}

// MARK: - Computed Properties

extension OrderListViewStatePresentationTests.ModalScenario {

    /// 沒有提示、篩選條件，以及五種面板與提示
    static var all: [Self] {
        [
            Self(viewState: .makeSample(), isPresenting: false),
            Self(viewState: .makeSample(datePeriod: .thisMonth), isPresenting: false),
            Self(
                viewState: .makeSample(
                    filterSheet: OrderFilterSheetContent(isDiscardConfirmationPresented: false)
                ),
                isPresenting: true
            ),
            Self(
                viewState: .makeSample(categoryPicker: OrderCategoryPickerContent()),
                isPresenting: true
            ),
            Self(
                viewState: .makeSample(
                    deleteConfirmation: OrderListDeleteConfirmation(
                        orderID: "O1",
                        customerName: "陳美惠"
                    )
                ),
                isPresenting: true
            ),
            Self(viewState: .makeSample(notice: .deleteFailed), isPresenting: true),
            Self(
                viewState: .makeSample(isAISummaryDisabledAlertPresented: true),
                isPresenting: true
            ),
        ]
    }
}

extension OrderListViewStatePresentationTests.FocusScenario {

    /// 兩個搜尋欄在面板開啟、詢問捨棄與關閉時，以及沒有聚焦的欄位
    static var all: [Self] {
        [
            Self(
                viewState: .makeSample(
                    filterSheet: OrderFilterSheetContent(isDiscardConfirmationPresented: false)
                ),
                current: .filterCategorySearch,
                expected: .filterCategorySearch
            ),
            Self(
                viewState: .makeSample(
                    filterSheet: OrderFilterSheetContent(isDiscardConfirmationPresented: true)
                ),
                current: .filterCategorySearch,
                expected: .filterCategorySearch
            ),
            Self(
                viewState: .makeSample(categoryPicker: OrderCategoryPickerContent()),
                current: .filterCategorySearch,
                expected: nil
            ),
            Self(
                viewState: .makeSample(categoryPicker: OrderCategoryPickerContent()),
                current: .categoryPickerSearch,
                expected: .categoryPickerSearch
            ),
            Self(viewState: .makeSample(), current: .categoryPickerSearch, expected: nil),
            Self(
                viewState: .makeSample(
                    filterSheet: OrderFilterSheetContent(isDiscardConfirmationPresented: false)
                ),
                current: nil,
                expected: nil
            ),
        ]
    }
}
