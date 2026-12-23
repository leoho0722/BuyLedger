//
//  CustomerRowTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/9/23.
//

import Foundation
import Testing

@testable import BuyLedger

/// `CustomerRow` 的單元測試，涵蓋客戶彙總列的營收歸屬與保留規則
struct CustomerRowTests {

    // spectra-scenario: customer-summary / Cancelled orders do not count toward spending
    // spectra-scenario: customer-summary / Merged orders are not double counted
    /// 驗證客戶彙總的消費與筆數只計入營收歸屬的訂單，合併來源與取消訂單不計入，合併結果計入，最近訂單日期仍取全部訂單
    @Test
    func aggregate_含取消與合併來源訂單_只計營收歸屬的消費與筆數() {
        // Given
        let orders = [
            LedgerOrder.fixture(
                id: "confirmed",
                customer: LedgerCustomer(name: "Amy", initials: "AM", tier: .regular),
                date: date(2026, 3, 1),
                chargedAmount: 100
            ),
            LedgerOrder.fixture(
                id: "cancelled",
                customer: LedgerCustomer(name: "Amy", initials: "AM", tier: .regular),
                status: .cancelled,
                date: date(2026, 3, 2),
                chargedAmount: 200
            ),
            LedgerOrder.fixture(
                id: "result",
                customer: LedgerCustomer(name: "Amy", initials: "AM", tier: .regular),
                date: date(2026, 3, 3),
                chargedAmount: 500,
                mergedSourceIDs: ["sourceA", "sourceB"]
            ),
            LedgerOrder.fixture(
                id: "sourceA",
                customer: LedgerCustomer(name: "Amy", initials: "AM", tier: .regular),
                date: date(2026, 3, 4),
                chargedAmount: 100
            ),
            LedgerOrder.fixture(
                id: "sourceB",
                customer: LedgerCustomer(name: "Amy", initials: "AM", tier: .regular),
                date: date(2026, 3, 5),
                chargedAmount: 200
            ),
        ]

        // When
        let amy = CustomerRow.aggregate(orders: orders).first { $0.name == "Amy" }

        // Then
        #expect(amy?.orderCount == 2)
        #expect(amy?.totalSpent == 600)
        #expect(amy?.lastOrderDate == date(2026, 3, 5))
    }

    // spectra-scenario: customer-summary / A customer with only cancelled orders stays visible
    /// 驗證只有取消訂單的客戶仍保留在名單中，消費與筆數都為零
    @Test
    func aggregate_只有取消訂單的客戶_保留列表且消費為零() {
        // Given
        let orders = [
            LedgerOrder.fixture(
                id: "cancelled",
                customer: LedgerCustomer(name: "Amy", initials: "AM", tier: .regular),
                status: .cancelled,
                date: date(2026, 3, 2),
                chargedAmount: 200
            ),
        ]

        // When
        let amy = CustomerRow.aggregate(orders: orders).first { $0.name == "Amy" }

        // Then
        #expect(amy?.orderCount == 0)
        #expect(amy?.totalSpent == 0)
    }

    // spectra-scenario: customer-summary / Customers with equal total spent are ordered by name
    /// 驗證累計消費相同的客戶依名稱排列，消費較高的客戶仍排在最前
    @Test
    func aggregate_累計消費相同_依名稱排列() {
        // Given
        let orders = [
            makeOrder(id: "1", customerName: "Bob", chargedAmount: 300),
            makeOrder(id: "2", customerName: "Amy", chargedAmount: 300),
            makeOrder(id: "3", customerName: "Cara", chargedAmount: 500),
        ]

        // When
        let rows = CustomerRow.aggregate(orders: orders)

        // Then
        #expect(rows.map(\.name) == ["Cara", "Amy", "Bob"])
    }

    // spectra-scenario: customer-summary / Customers with equal total spent are ordered by name
    /// 驗證十二位消費相同的客戶依名稱中的數字由小到大排列，重算二十次的順序都相同
    @Test
    func aggregate_多位客戶消費相同_重算後順序不變() {
        // Given
        let orders = [7, 12, 3, 10, 1, 9, 5, 11, 2, 8, 6, 4].map {
            makeOrder(id: "O\($0)", customerName: "Item \($0)", chargedAmount: 300)
        }
        let expectedNames = [
            "Item 1",
            "Item 2",
            "Item 3",
            "Item 4",
            "Item 5",
            "Item 6",
            "Item 7",
            "Item 8",
            "Item 9",
            "Item 10",
            "Item 11",
            "Item 12",
        ]

        // When
        let results = (0..<20).map { _ in
            CustomerRow.aggregate(orders: orders).map(\.name)
        }

        // Then
        #expect(results == Array(repeating: expectedNames, count: 20))
    }
}

// MARK: - Private Method

private extension CustomerRowTests {

    /// 建立只區分客戶與收款金額的訂單，日期固定為 2026 年 3 月 1 日
    ///
    /// - Parameters:
    ///   - id: 訂單識別值
    ///   - customerName: 客戶名稱
    ///   - chargedAmount: 客戶實付金額
    /// - Returns: 建立的測試訂單
    func makeOrder(id: String, customerName: String, chargedAmount: Decimal) -> LedgerOrder {
        LedgerOrder.fixture(
            id: id,
            customer: LedgerCustomer(name: customerName, initials: "XX", tier: .regular),
            date: date(2026, 3, 1),
            chargedAmount: chargedAmount
        )
    }

    /// 以固定的公曆與 UTC 時區建立指定年月日的日期，確保跨機器一致
    ///
    /// - Parameters:
    ///   - year: 西元年
    ///   - month: 月份
    ///   - day: 日期
    /// - Returns: 指定日期 UTC 零時的時間值
    func date(_ year: Int, _ month: Int, _ day: Int) -> Date {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0) ?? .gmt
        guard let date = calendar.date(
            from: DateComponents(year: year, month: month, day: day)
        ) else {
            // 日期皆為測試固定值，無法建立代表前置資料有誤，後續比對無法繼續
            preconditionFailure("測試日期建立失敗")
        }
        return date
    }
}
