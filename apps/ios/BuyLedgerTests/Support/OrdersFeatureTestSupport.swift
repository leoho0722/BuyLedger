//
//  OrdersFeatureTestSupport.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/5/1.
//

import ComposableArchitecture
import Foundation

@testable import BuyLedger

/// 提供訂單分頁測試共用的固定時間、訂單、容器狀態與表單狀態
enum OrdersFeatureTestSupport {

    // MARK: - Properties

    /// 測試用的固定現在時間 (表單與訂單日期的基準)
    static let now = Date(timeIntervalSince1970: 1_780_000_000)

    /// 測試用的固定行事曆 (與 `now` 組成日期脈絡)
    static let calendar = TestDependencies.fixedCalendar
}

// MARK: - Internal Method

extension OrdersFeatureTestSupport {

    /// 建立只有一個類別的最小訂單，其餘欄位填零值或固定值
    ///
    /// - Parameters:
    ///   - id: 訂單識別值
    ///   - category: 商品類別
    ///   - status: 訂單狀態
    ///   - paymentMethod: 付款方式
    /// - Returns: 建立的測試訂單
    static func makeOrder(
        id: String,
        category: String,
        status: OrderStatus = .quoting,
        paymentMethod: String = "付款"
    ) -> LedgerOrder {
        OrdersFeatureTestSupport.makeOrder(
            id: id,
            categories: [category],
            status: status,
            paymentMethod: paymentMethod
        )
    }

    /// 建立可指定多個類別與開團名稱的最小訂單，其餘欄位填零值或固定值
    ///
    /// - Parameters:
    ///   - id: 訂單識別值
    ///   - categories: 商品類別
    ///   - status: 訂單狀態
    ///   - paymentMethod: 付款方式
    ///   - campaignNames: 開團名稱
    /// - Returns: 建立的測試訂單
    static func makeOrder(
        id: String,
        categories: [String],
        status: OrderStatus = .quoting,
        paymentMethod: String = "付款",
        campaignNames: [String] = []
    ) -> LedgerOrder {
        LedgerOrder(
            id: id,
            customer: LedgerCustomer(name: "客戶", initials: "XX", tier: .new),
            status: status,
            currency: .twd,
            date: TestDependencies.fixedNow,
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
            categories: categories,
            paymentMethod: paymentMethod,
            notes: "",
            reconciliationStatus: "",
            campaignNames: campaignNames,
            paymentReceiptStatus: .pending,
            isCashOnDelivery: false,
            photos: [],
            mergedSourceIDs: []
        )
    }

    /// 建立只變更狀態的訂單複本
    ///
    /// - Parameters:
    ///   - order: 要複製的訂單
    ///   - status: 要套用的訂單狀態
    /// - Returns: 套用新狀態後的訂單
    static func withStatus(_ order: LedgerOrder, status: OrderStatus) -> LedgerOrder {
        LedgerOrder(
            id: order.id,
            customer: order.customer,
            status: status,
            currency: order.currency,
            date: order.date,
            items: order.items,
            itemCost: order.itemCost,
            domesticShipping: order.domesticShipping,
            internationalShipping: order.internationalShipping,
            foreignDomesticShipping: order.foreignDomesticShipping,
            cardFeeRate: order.cardFeeRate,
            platformFeeRate: order.platformFeeRate,
            paymentFeeRate: order.paymentFeeRate,
            chargedAmount: order.chargedAmount,
            cardlessDeductionAmount: order.cardlessDeductionAmount,
            cardlessSupplementAmount: order.cardlessSupplementAmount,
            orderSource: order.orderSource,
            categories: order.categories,
            paymentMethod: order.paymentMethod,
            notes: order.notes,
            reconciliationStatus: order.reconciliationStatus,
            campaignNames: order.campaignNames,
            paymentReceiptStatus: order.paymentReceiptStatus,
            isCashOnDelivery: order.isCashOnDelivery,
            photos: order.photos,
            mergedSourceIDs: order.mergedSourceIDs
        )
    }

    /// 以唯讀常數目錄建立已有「美妝」類別且開著編輯表單的訂單分頁狀態
    ///
    /// - Returns: `OrdersFeature.State` 值，可直接作為 `TestStore` 的初始狀態
    static func makeOptionState() -> OrdersFeature.State {
        withDependencies {
            $0.defaultInMemoryStorage = InMemoryStorage()
        } operation: {
            var state = OrdersFeature.State()
            state.refreshDateContext(
                now: TestDependencies.fixedNow,
                calendar: TestDependencies.fixedCalendar
            )
            state.$lookupCatalog = SharedReader(value: LookupCatalog(categories: ["美妝"]))
            state.list.$lookupCatalog = state.$lookupCatalog
            state.presentation.destination = .edit(
                OrderEditFeature.State(
                    id: UUID(0),
                    options: OrderEditOptions(
                        categories: ["美妝"],
                        calendar: TestDependencies.fixedCalendar
                    ),
                    currentDate: TestDependencies.fixedNow
                )
            )
            state.presentation.destination?.modify(\.edit) {
                $0.draft.categories = ["美妝"]
            }
            return state
        }
    }

    /// 建立含可合併、已合併與已取消訂單各一筆的 `OrdersFeature` 狀態，供資格判斷的參數化測試共用
    ///
    /// - Returns: 訂單 A 可合併、M 已合併、X 已取消的 `OrdersFeature` 狀態
    static func makeRuleState() -> OrdersFeature.State {
        OrdersFeatureTestSupport.makeState(orders: [
            LedgerOrder.fixture(id: "A"),
            LedgerOrder.fixture(id: "M", status: .merged),
            LedgerOrder.fixture(id: "X", status: .cancelled),
        ])
    }

    /// 以獨立的記憶體儲存建立 `OrdersFeature` 狀態，主檔與幣別不會外溢到其他測試
    ///
    /// - Parameter orders: 初始狀態要放入的訂單
    /// - Returns: `OrdersFeature` 的初始狀態
    static func makeState(orders: [LedgerOrder]) -> OrdersFeature.State {
        withDependencies {
            $0.defaultInMemoryStorage = InMemoryStorage()
        } operation: {
            OrdersFeature.State(orders: orders)
        }
    }
}
