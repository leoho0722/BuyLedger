//
//  OrderListFeatureFilterLabelsTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/10/9.
//

import ComposableArchitecture
import Foundation
import Testing

@testable import BuyLedger

/// `OrderListFeature` 的單元測試，涵蓋篩選觸發鈕的標題與啟用狀態
struct OrderListFeatureFilterLabelsTests {

    /// 驗證類別標題依語言及已選數量顯示全部、單一名稱或項數
    ///
    /// - Parameter testCase: 已選類別、顯示語言與預期標題
    @Test(arguments: Self.categoryFilterTitleCases)
    func categoryFilterTitle_各種選取集合_顯示對應標題(testCase: CategoryFilterTitleCase) {
        // Given
        var state = OrderListFeatureTestSupport.makeState()
        state.selectedCategories = testCase.categories

        // When
        let title = state.categoryFilterTitle(locale: testCase.language.locale)

        // Then
        #expect(title.key == testCase.expectedKey)
        #expect(testCase.language.resolve(title) == testCase.expectedTitle)
    }

    /// 驗證付款方式標題在未選與已選時依 App 語言解析，名稱與 catalog key 相同時保留原文
    ///
    /// - Parameter testCase: 付款方式、App 語言與標題預期
    @Test(arguments: Self.paymentMethodFilterTitleCases)
    func paymentMethodFilterTitle_各種付款方式與語言_顯示對應標題(testCase: PaymentMethodFilterTitleCase) {
        // Given
        var state = OrderListFeatureTestSupport.makeState()
        state.selectedPaymentMethod = testCase.paymentMethod

        // When
        let title = state.paymentMethodFilterTitle(locale: testCase.language.locale)

        // Then
        #expect(title.key == "orders.filter.label.paymentMethodFormat")
        #expect(testCase.language.resolve(title) == testCase.expected)
    }

    /// 驗證未選任何類別時，`hasCategoryFilter` 為 `false`
    @Test
    func hasCategoryFilter_未選類別_回傳否() {
        // Given
        let state = OrderListFeatureTestSupport.makeState()

        // When
        let hasCategoryFilter = state.hasCategoryFilter

        // Then
        #expect(hasCategoryFilter == false)
    }

    /// 驗證已選取美妝類別時，`hasCategoryFilter` 為 `true`
    @Test
    func hasCategoryFilter_已選類別_回傳是() {
        // Given
        var state = OrderListFeatureTestSupport.makeState()
        state.selectedCategories = ["美妝"]

        // When
        let hasCategoryFilter = state.hasCategoryFilter

        // Then
        #expect(hasCategoryFilter == true)
    }

    /// 驗證未選任何付款方式時，`hasPaymentMethodFilter` 為 `false`
    @Test
    func hasPaymentMethodFilter_未選付款方式_回傳否() {
        // Given
        let state = OrderListFeatureTestSupport.makeState()

        // When
        let hasPaymentMethodFilter = state.hasPaymentMethodFilter

        // Then
        #expect(hasPaymentMethodFilter == false)
    }

    /// 驗證已選取信用卡付款方式時，`hasPaymentMethodFilter` 為 `true`
    @Test
    func hasPaymentMethodFilter_已選付款方式_回傳是() {
        // Given
        var state = OrderListFeatureTestSupport.makeState()
        state.selectedPaymentMethod = "信用卡"

        // When
        let hasPaymentMethodFilter = state.hasPaymentMethodFilter

        // Then
        #expect(hasPaymentMethodFilter == true)
    }

    /// 驗證主檔或訂單任一處有非空白類別時，`hasAvailableCategories` 回傳 `true`，全為空白或皆無時回傳 `false`
    ///
    /// - Parameter testCase: 主檔類別、訂單類別與預期可用狀態的案例
    @Test(arguments: [
        AvailableCategoriesCase(catalogCategories: [], orderCategories: [], isAvailable: false),
        AvailableCategoriesCase(
            catalogCategories: ["beauty"],
            orderCategories: [],
            isAvailable: true
        ),
        AvailableCategoriesCase(
            catalogCategories: [],
            orderCategories: ["  ", "\n\t"],
            isAvailable: false
        ),
        AvailableCategoriesCase(
            catalogCategories: [],
            orderCategories: ["snacks"],
            isAvailable: true
        ),
    ])
    func hasAvailableCategories_主檔與訂單類別組合_依是否有非空白類別回傳(testCase: AvailableCategoriesCase) {
        // Given
        let state = OrderListFeatureTestSupport.makeState(orders: [
            LedgerOrder.fixture(id: "O1", categories: testCase.orderCategories),
        ])
        state.$lookupCatalog = SharedReader(
            value: LookupCatalog(categories: testCase.catalogCategories)
        )

        // When
        let hasAvailableCategories = state.hasAvailableCategories

        // Then
        #expect(hasAvailableCategories == testCase.isAvailable)
    }
}

// MARK: - Nested Types

extension OrderListFeatureFilterLabelsTests {

    /// 主檔與訂單類別組合及是否有可用類別的案例
    struct AvailableCategoriesCase: Sendable {

        /// 主檔類別清單
        let catalogCategories: [String]

        /// 訂單商品類別清單
        let orderCategories: [String]

        /// 是否存在可用商品類別
        let isAvailable: Bool
    }

    /// 類別觸發鈕標題的測試案例，含已選類別、顯示語言與預期結果
    struct CategoryFilterTitleCase: Sendable {

        /// 已套用類別
        let categories: Set<String>

        /// 顯示語言
        let language: AppLanguage

        /// 預期的觸發鈕標題
        let expectedTitle: String

        /// 標題使用的 catalog key
        let expectedKey: String
    }

    /// 付款方式篩選標題的測試案例，含付款方式名稱、顯示語言與預期結果
    struct PaymentMethodFilterTitleCase: Sendable {

        /// 要顯示的付款方式名稱；`nil` 代表全部
        let paymentMethod: String?

        /// 使用的 App 語言
        let language: AppLanguage

        /// 依語言解析後的固定文字
        let expected: String
    }
}

// MARK: - Private Method

private extension OrderListFeatureFilterLabelsTests {

    /// 各種選取集合與語言的標題預期
    static var categoryFilterTitleCases: [CategoryFilterTitleCase] {
        [
            CategoryFilterTitleCase(
                categories: [],
                language: .traditionalChinese,
                expectedTitle: "類別：全部",
                expectedKey: "orders.filter.label.categoryFormat"
            ),
            CategoryFilterTitleCase(
                categories: ["beauty"],
                language: .traditionalChinese,
                expectedTitle: "類別：beauty",
                expectedKey: "orders.filter.label.categoryFormat"
            ),
            CategoryFilterTitleCase(
                categories: ["beauty", "snacks"],
                language: .traditionalChinese,
                expectedTitle: "類別：2 項",
                expectedKey: "orders.filter.label.categoryCountFormat"
            ),
            CategoryFilterTitleCase(
                categories: ["beauty", "snacks", "books"],
                language: .traditionalChinese,
                expectedTitle: "類別：3 項",
                expectedKey: "orders.filter.label.categoryCountFormat"
            ),
            CategoryFilterTitleCase(
                categories: [],
                language: .english,
                expectedTitle: "Category: All",
                expectedKey: "orders.filter.label.categoryFormat"
            ),
            CategoryFilterTitleCase(
                categories: ["beauty"],
                language: .english,
                expectedTitle: "Category: beauty",
                expectedKey: "orders.filter.label.categoryFormat"
            ),
            CategoryFilterTitleCase(
                categories: ["beauty", "snacks"],
                language: .english,
                expectedTitle: "Categories: 2",
                expectedKey: "orders.filter.label.categoryCountFormat"
            ),
            CategoryFilterTitleCase(
                categories: ["beauty", "snacks", "books"],
                language: .english,
                expectedTitle: "Categories: 3",
                expectedKey: "orders.filter.label.categoryCountFormat"
            ),
        ]
    }

    /// 各種付款方式與語言的標題預期，名稱與 catalog key 相同時保留原文
    static var paymentMethodFilterTitleCases: [PaymentMethodFilterTitleCase] {
        [
            PaymentMethodFilterTitleCase(
                paymentMethod: nil,
                language: .traditionalChinese,
                expected: "付款方式：全部"
            ),
            PaymentMethodFilterTitleCase(
                paymentMethod: nil,
                language: .english,
                expected: "Payment Method: All"
            ),
            PaymentMethodFilterTitleCase(
                paymentMethod: "common.action.label.all",
                language: .english,
                expected: "Payment Method: common.action.label.all"
            ),
        ]
    }
}
