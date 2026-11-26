//
//  OrderFilterSelectionTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/8/2.
//

import Testing

@testable import BuyLedger

/// `OrderFilterSelection` 的單元測試，涵蓋 `isActive` 的真值表
struct OrderFilterSelectionTests {

    /// 驗證日期、類別或付款方式任一偏離預設時篩選啟用，類別集合只要非空即算啟用 (連只含空字串也算)，三者皆為預設時停用
    ///
    /// - Parameter testCase: 已套用的日期、類別、付款方式與預期的啟用狀態
    @Test(arguments: [
        ActiveFilterCase(
            date: OrderDatePeriod.all,
            categories: Set<String>(),
            paymentMethod: nil,
            isActive: false
        ),
        ActiveFilterCase(
            date: .thisWeek,
            categories: Set<String>(),
            paymentMethod: nil,
            isActive: true
        ),
        ActiveFilterCase(
            date: .all,
            categories: Set<String>(["美妝"]),
            paymentMethod: nil,
            isActive: true
        ),
        ActiveFilterCase(
            date: .all,
            categories: Set<String>(),
            paymentMethod: "信用卡",
            isActive: true
        ),
        ActiveFilterCase(
            date: .thisWeek,
            categories: Set<String>(["美妝"]),
            paymentMethod: nil,
            isActive: true
        ),
        ActiveFilterCase(
            date: .thisWeek,
            categories: Set<String>(),
            paymentMethod: "信用卡",
            isActive: true
        ),
        ActiveFilterCase(
            date: .all,
            categories: Set<String>(["美妝"]),
            paymentMethod: "信用卡",
            isActive: true
        ),
        ActiveFilterCase(
            date: .thisWeek,
            categories: Set<String>(["美妝"]),
            paymentMethod: "信用卡",
            isActive: true
        ),
        ActiveFilterCase(
            date: .all,
            categories: Set<String>(["美妝", "書籍"]),
            paymentMethod: nil,
            isActive: true
        ),
        ActiveFilterCase(
            date: .all,
            categories: Set<String>([""]),
            paymentMethod: nil,
            isActive: true
        ),
    ])
    func isActive_各種篩選值_依非預設值判斷(testCase: ActiveFilterCase) {
        // Given
        let selection = OrderFilterSelection(
            datePeriod: testCase.date,
            categories: testCase.categories,
            paymentMethod: testCase.paymentMethod
        )

        // When
        let hasActiveFilter = selection.isActive

        // Then
        #expect(hasActiveFilter == testCase.isActive)
    }
}

// MARK: - Nested Types

extension OrderFilterSelectionTests {

    /// 篩選條件與預期啟用狀態的案例
    struct ActiveFilterCase: Sendable {

        /// 日期區間
        let date: OrderDatePeriod

        /// 類別集合
        let categories: Set<String>

        /// 付款方式，`nil` 代表全部
        let paymentMethod: String?

        /// 是否預期有啟用篩選條件
        let isActive: Bool
    }
}
