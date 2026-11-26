//
//  OrderListFeatureTestSupport.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/10/9.
//

import ComposableArchitecture
import Foundation

@testable import BuyLedger

/// 提供訂單清單測試共用的固定日期狀態、清除篩選資料與最小訂單
enum OrderListFeatureTestSupport {}

// MARK: - Internal Method

extension OrderListFeatureTestSupport {

    /// 建立固定日期與唯讀訂單的清單，不讀取系統時間
    ///
    /// - Parameter orders: 初始訂單
    /// - Returns: 清單測試的初始狀態
    static func makeState(orders: [LedgerOrder] = []) -> OrderListFeature.State {
        let sharedOrders = Shared<[LedgerOrder]>(value: [])
        sharedOrders.withLock {
            $0 = orders
        }
        var state = OrderListFeature.State(orders: SharedReader(sharedOrders))
        state.dateContext = OrderDateContext(
            now: TestDependencies.fixedNow,
            calendar: TestDependencies.fixedCalendar
        )
        return state
    }

    /// 建立含 `purchased` 狀態、Alice 搜尋與三項篩選的清單狀態，並附上各自不相符的反例訂單
    ///
    /// - Returns: 套用狀態、搜尋與三項篩選後的清單狀態，只剩符合全部條件的一筆
    static func makeClearFiltersState() -> OrderListFeature.State {
        let alice = LedgerCustomer(name: "Alice", initials: "AL", tier: .regular)
        let bob = LedgerCustomer(name: "Bob", initials: "BO", tier: .regular)
        let now = TestDependencies.fixedNow
        let previousMonth = now.addingTimeInterval(-3_456_000)
        var state = OrderListFeatureTestSupport.makeState(orders: [
            LedgerOrder.fixture(
                id: "wrongCustomer",
                customer: bob,
                status: .purchased,
                date: now,
                categories: ["beauty"],
                paymentMethod: "現金"
            ),
            LedgerOrder.fixture(
                id: "wrongStatus",
                customer: alice,
                status: .quoting,
                date: now,
                categories: ["beauty"],
                paymentMethod: "現金"
            ),
            LedgerOrder.fixture(
                id: "restored",
                customer: alice,
                status: .purchased,
                date: previousMonth,
                categories: ["books"],
                paymentMethod: "信用卡"
            ),
            LedgerOrder.fixture(
                id: "dateOnly",
                customer: alice,
                status: .purchased,
                date: previousMonth,
                categories: ["beauty"],
                paymentMethod: "現金"
            ),
            LedgerOrder.fixture(
                id: "categoryOnly",
                customer: alice,
                status: .purchased,
                date: now,
                categories: ["books"],
                paymentMethod: "現金"
            ),
            LedgerOrder.fixture(
                id: "paymentOnly",
                customer: alice,
                status: .purchased,
                date: now,
                categories: ["beauty"],
                paymentMethod: "信用卡"
            ),
            LedgerOrder.fixture(
                id: "matched",
                customer: alice,
                status: .purchased,
                date: now,
                categories: ["beauty"],
                paymentMethod: "現金"
            ),
        ])
        state.selectedStatus = .status(.purchased)
        state.searchText = "Alice"
        state.selectedDatePeriod = .thisMonth
        state.selectedCategories = ["beauty"]
        state.selectedPaymentMethod = "現金"
        state.$lookupCatalog = SharedReader(value: LookupCatalog())
        return state
    }

    /// 建立僅供篩選測試使用的最小訂單；非相關欄位以零值或佔位填入
    ///
    /// - Parameters:
    ///   - id: 訂單識別值
    ///   - status: 訂單狀態
    ///   - date: 訂單日期
    ///   - category: 商品類別
    ///   - paymentMethod: 付款方式
    /// - Returns: 建立的測試訂單
    static func makeOrder(
        id: String,
        status: OrderStatus = .quoting,
        date: Date = TestDependencies.fixedNow,
        category: String = "類別",
        paymentMethod: String = "付款"
    ) -> LedgerOrder {
        LedgerOrder(
            id: id,
            customer: LedgerCustomer(name: "客戶\(id)", initials: "XX", tier: .new),
            status: status,
            currency: .twd,
            date: date,
            items: [
                LedgerOrderItem(
                    id: UUID(0),
                    name: "商品",
                    quantity: 1,
                    unitPrice: 100
                ),
            ],
            itemCost: 0,
            domesticShipping: 0,
            internationalShipping: 0,
            foreignDomesticShipping: 0,
            cardFeeRate: 0,
            platformFeeRate: 0,
            paymentFeeRate: 0,
            chargedAmount: 0,
            cardlessDeductionAmount: 0,
            cardlessSupplementAmount: 0,
            orderSource: "來源",
            categories: [category],
            paymentMethod: paymentMethod,
            notes: "",
            reconciliationStatus: "",
            campaignNames: [],
            paymentReceiptStatus: .pending,
            isCashOnDelivery: false,
            photos: [],
            mergedSourceIDs: []
        )
    }
}
