//
//  CustomersViewStateTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedCoreModel
import BuyLedgerSharedPresentation
import Foundation
import Testing

@testable import BuyLedger

/// `CustomersViewState` 的單元測試，涵蓋共用狀態的對映與由客戶列推導的呈現規則
@MainActor
struct CustomersViewStateTests {

    // MARK: - Properties

    /// 收下讀不懂的欄位紀錄
    private let faults = EventLog()

    /// 測試使用的讀取器，紀錄寫進 `faults`
    private let reader: SharedFieldReader

    // MARK: - Init

    /// 建立把紀錄寫進 `faults` 的讀取器
    init() {
        let faults = faults
        reader = SharedFieldReader(screenName: "客戶頁", record: { faults.append($0) })
    }

    // spectra-scenario: customer-summary / Empty state when there are no orders
    // spectra-scenario: customer-summary / Empty state when there are no orders / screen state by order load state
    /// 驗證四種讀取結果各對映成一種畫面，讀取中與失敗時不顯示空名單
    ///
    /// - Parameter scenario: 讀取結果與預期畫面
    @Test(
        "讀取中、失敗、沒有客戶與有客戶各顯示對應的畫面",
        arguments: ScreenStateScenario.allCases
    )
    func init_各種讀取結果_對映成對應畫面(scenario: ScreenStateScenario) {
        // Given
        let state = makeState(for: scenario)

        // When
        let viewState = CustomersViewState(state, reader: .failingOnUnreadable)

        // Then
        #expect(viewState.screenState == scenario.expectedScreenState)
        #expect(viewState.customers.map(\.name) == scenario.expectedNames)
    }

    /// 驗證客戶列的每個欄位都對映到畫面值，金額由字串轉成 `Decimal`，日期由毫秒轉成 `Date`
    @Test("客戶列的金額、日期與其他欄位逐一對映")
    func init_客戶列_欄位逐一對映() {
        // Given
        let state = makeLoadedState([
            SharedPresentation.customers.CustomerItem(
                name: "Amy",
                tier: .VIP,
                orderCount: 2,
                totalSpent: "830.5",
                lastOrderEpochMillis: 1_775_793_600_000
            ),
        ])

        // When
        let viewState = CustomersViewState(state, reader: .failingOnUnreadable)

        // Then
        #expect(
            viewState.customers == [
                CustomerSummary(
                    name: "Amy",
                    tier: .vip,
                    orderCount: 2,
                    totalSpent: Decimal(literal: "830.5"),
                    lastOrderDate: Date(timeIntervalSince1970: 1_775_793_600)
                ),
            ]
        )
        #expect(viewState.customers.map(\.id) == ["Amy"])
    }

    /// 驗證共用模組的三種分級各對映成 App 的分級
    @Test("三種客戶分級對映成 App 的分級")
    func init_三種分級_對映成App的分級() {
        // Given
        let state = makeLoadedState([
            SharedPresentation.customers.CustomerItem(
                name: "New",
                tier: .NEW,
                orderCount: 1,
                totalSpent: "3",
                lastOrderEpochMillis: 0
            ),
            SharedPresentation.customers.CustomerItem(
                name: "Regular",
                tier: .REGULAR,
                orderCount: 1,
                totalSpent: "2",
                lastOrderEpochMillis: 0
            ),
            SharedPresentation.customers.CustomerItem(
                name: "Vip",
                tier: .VIP,
                orderCount: 1,
                totalSpent: "1",
                lastOrderEpochMillis: 0
            ),
        ])

        // When
        let viewState = CustomersViewState(state, reader: .failingOnUnreadable)

        // Then
        #expect(viewState.customers.map(\.tier) == [.new, .regular, .vip])
    }

    // spectra-scenario: shared-presentation-store / A malformed amount in a row
    /// 驗證金額字串格式錯誤時沒有金額而不是 0，並記一筆只有欄位名稱的紀錄
    @Test("金額格式錯誤時沒有金額，紀錄只寫欄位名稱")
    func init_金額格式錯誤_沒有金額並只記欄位名稱() {
        // Given
        let state = makeLoadedState([makeItem(name: "Amy", totalSpent: "1,5")])

        // When
        let viewState = CustomersViewState(state, reader: reader)

        // Then
        #expect(viewState.customers.map(\.totalSpent) == [nil])
        #expect(faults.events == ["客戶頁的欄位讀不懂：totalSpent"])
    }

    /// 驗證客戶超過三位時，強調區塊只取前三位，並依序標示第一到第三名
    @Test("超過三位客戶時只列前三名")
    func topCustomers_多於三位客戶_取前三並依序標示名次() {
        // Given
        let state = makeLoadedState([
            makeItem(name: "Amy", totalSpent: "500"),
            makeItem(name: "Bob", totalSpent: "400"),
            makeItem(name: "Cara", totalSpent: "300"),
            makeItem(name: "Dan", totalSpent: "100"),
        ])

        // When
        let topCustomers = CustomersViewState(state, reader: .failingOnUnreadable).topCustomers

        // Then
        #expect(topCustomers.map(\.rank) == [1, 2, 3])
        #expect(topCustomers.map(\.customer.name) == ["Amy", "Bob", "Cara"])
        #expect(topCustomers.map(\.id) == ["Amy", "Bob", "Cara"])
    }

    /// 驗證客戶不足三位時，強調區塊只列出既有客戶，從第一名起算
    @Test("不足三位客戶時只列出既有客戶")
    func topCustomers_不足三位_只列出既有客戶() {
        // Given
        let state = makeLoadedState([
            makeItem(name: "Bob", totalSpent: "400"),
            makeItem(name: "Amy", totalSpent: "300"),
        ])

        // When
        let topCustomers = CustomersViewState(state, reader: .failingOnUnreadable).topCustomers

        // Then
        #expect(topCustomers.map(\.rank) == [1, 2])
        #expect(topCustomers.map(\.customer.name) == ["Bob", "Amy"])
    }

    /// 驗證消費相同時沿用共用模組給的順序標示名次，畫面不重新排序
    @Test("消費相同的客戶沿用共用模組的順序")
    func topCustomers_消費相同_沿用共用模組的順序() {
        // Given
        let state = makeLoadedState([
            makeItem(name: "Cara", totalSpent: "300"),
            makeItem(name: "Bob", totalSpent: "300"),
            makeItem(name: "Amy", totalSpent: "300"),
            makeItem(name: "Dan", totalSpent: "300"),
        ])

        // When
        let topCustomers = CustomersViewState(state, reader: .failingOnUnreadable).topCustomers

        // Then
        #expect(topCustomers.map(\.rank) == [1, 2, 3])
        #expect(topCustomers.map(\.customer.name) == ["Cara", "Bob", "Amy"])
    }

    /// 驗證英文與正體中文環境都以「Top 3」顯示強調區塊標題
    ///
    /// - Parameter language: 解析標題的 App 語言
    @Test(
        "強調區塊標題在兩種語言都顯示前三名",
        arguments: [AppLanguage.english, .traditionalChinese]
    )
    func topCountLabel_英文或正體中文_顯示前三名(language: AppLanguage) {
        // Given
        let viewState = CustomersViewState(content: .loaded([], topCustomerLimit: 3))

        // When
        let label = viewState.topCountLabel

        // Then
        #expect(label.key == "customers.list.label.topCount")
        #expect(language.resolve(label) == "Top 3")
    }
}

// MARK: - Nested Types

extension CustomersViewStateTests {

    /// 一種讀取結果與預期畫面
    enum ScreenStateScenario: CaseIterable, Sendable {

        /// 還沒有讀到訂單
        case loading

        /// 第一次讀取就失敗
        case failed

        /// 讀完沒有任何客戶
        case noCustomers

        /// 讀到一位客戶
        case oneCustomer
    }
}

private extension CustomersViewStateTests.ScreenStateScenario {

    /// 預期顯示的畫面
    var expectedScreenState: CustomersViewState.ScreenState {
        switch self {
        case .loading:
            .loading

        case .failed:
            .failed("orders.general.message.ordersLoadFailed")

        case .noCustomers:
            .empty

        case .oneCustomer:
            .customers
        }
    }

    /// 預期的客戶姓名
    var expectedNames: [String] {
        switch self {
        case .loading, .failed, .noCustomers:
            []

        case .oneCustomer:
            ["Amy"]
        }
    }
}

// MARK: - Private Method

private extension CustomersViewStateTests {

    /// 建立情境對應的共用模組狀態
    ///
    /// - Parameter scenario: 讀取結果
    /// - Returns: 共用模組的客戶頁狀態
    func makeState(
        for scenario: ScreenStateScenario
    ) -> SharedPresentation.customers.CustomersState {
        switch scenario {
        case .loading:
            SharedPresentation.customers.CustomersState(
                content: SharedPresentation.customers.CustomersContent.Loading.shared
            )

        case .failed:
            SharedPresentation.customers.CustomersState(
                content: SharedPresentation.customers.CustomersContent.Failed.shared
            )

        case .noCustomers:
            makeLoadedState([])

        case .oneCustomer:
            makeLoadedState([makeItem(name: "Amy", totalSpent: "300")])
        }
    }

    /// 建立已讀到客戶列的共用模組狀態
    ///
    /// - Parameter items: 依顯示順序的客戶列
    /// - Returns: 共用模組的客戶頁狀態
    func makeLoadedState(
        _ items: [SharedPresentation.customers.CustomerItem]
    ) -> SharedPresentation.customers.CustomersState {
        SharedPresentation.customers.CustomersState(
            content: SharedPresentation.customers.CustomersContent.Loaded(customers: items)
        )
    }

    /// 建立只區分姓名與累計消費的客戶列
    ///
    /// - Parameters:
    ///   - name: 客戶姓名
    ///   - totalSpent: 累計消費的字串
    /// - Returns: 共用模組的客戶列
    func makeItem(
        name: String,
        totalSpent: String
    ) -> SharedPresentation.customers.CustomerItem {
        SharedPresentation.customers.CustomerItem(
            name: name,
            tier: .REGULAR,
            orderCount: 1,
            totalSpent: totalSpent,
            lastOrderEpochMillis: 0
        )
    }
}
