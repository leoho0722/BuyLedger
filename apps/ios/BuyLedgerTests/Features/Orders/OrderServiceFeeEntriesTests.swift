//
//  OrderServiceFeeEntriesTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/11/18.
//

import Foundation
import Testing

@testable import BuyLedger

/// `OrderService` 的單元測試，涵蓋訂單費用快照在記錄與領域型別之間的互轉與落盤
struct OrderServiceFeeEntriesTests {

    // MARK: - Properties

    /// 四筆費用快照，列舉的每個 case 至少出現一次
    private let feeEntries = [
        OrderFeeEntry(
            name: "刷卡手續費",
            calculation: .rate,
            rateBase: .foreignCardPayment,
            rounding: .unrounded,
            value: 2,
            origin: .other
        ),
        OrderFeeEntry(
            name: "平台手續費",
            calculation: .rate,
            rateBase: .chargedAmount,
            rounding: .roundUp,
            value: 3,
            origin: .orderSource
        ),
        OrderFeeEntry(
            name: "金流手續費",
            calculation: .fixedAmount,
            rateBase: .chargedAmount,
            rounding: .roundHalfUp,
            value: 30,
            origin: .paymentMethod
        ),
        OrderFeeEntry(
            name: "其他費用",
            calculation: .fixedAmount,
            rateBase: .foreignCardPayment,
            rounding: .roundDown,
            value: 15,
            origin: .other
        ),
    ]

    /// 驗證含費用快照的訂單寫入後，清單讀取還原相同順序與欄位的領域費用快照
    ///
    /// - Throws: 測試資料寫入或讀取失敗時丟出 `.saveFailed(underlying:)` 或
    ///   `.fetchFailed(underlying:)`；讀回清單不是一筆時由 `#require` 丟出測試斷言錯誤
    @Test
    func fetchOrders_訂單含費用快照_還原相同的領域費用快照() async throws {
        // Given
        let database = BuyLedgerDatabaseTestSupport.makeInMemoryDatabase()
        let order = LedgerOrder.fixture(id: "ORDER-FEES", feeEntries: feeEntries)
        try await OrderServiceTestSupport.seed([order], database: database)
        let service = OrderServiceTestSupport.makeService(database: database)

        // When
        let orders = try await service.fetchOrders()

        // Then
        try #require(orders.count == 1)
        #expect(orders.first?.feeEntries == feeEntries)
    }

    /// 驗證更新既有訂單時，新的費用快照落盤並取代舊值，不新增重複列
    ///
    /// - Throws: 測試資料寫入或讀取失敗時丟出 `.saveFailed(underlying:)` 或
    ///   `.fetchFailed(underlying:)`；讀回訂單不存在時由 `#require` 丟出測試斷言錯誤
    @Test
    func saveOrder_更新既有訂單的費用快照_新值落盤並取代舊值() async throws {
        // Given
        let database = BuyLedgerDatabaseTestSupport.makeInMemoryDatabase()
        let original = LedgerOrder.fixture(id: "ORDER-FEES", feeEntries: [feeEntries[0]])
        try await OrderServiceTestSupport.seed([original], database: database)
        let service = OrderServiceTestSupport.makeService(database: database)
        let changed = original.rebuilt(feeEntries: [feeEntries[2], feeEntries[3]])

        // When
        try await service.saveOrder(changed, original)

        // Then
        let stored = try #require(
            try await OrderServiceTestSupport.fetchOrder(id: original.id, from: database)
        )
        #expect(stored.feeEntries == [feeEntries[2], feeEntries[3]])
    }
}
