//
//  DashboardStatsComparisonTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/10/16.
//

import Foundation
import Testing

@testable import BuyLedger

/// `DashboardStats` 的單元測試，涵蓋本月與上月的成長率計算
struct DashboardStatsComparisonTests {

    /// 驗證本月與上月都有訂單時，`revenueDelta` 與 `profitDelta` 以上月的絕對值為分母計算
    @Test
    func revenueDelta_上月有資料_計算營業額與獲利成長率() {
        // Given
        let orders = [
            DashboardStatsTestSupport.makeOrder(
                id: "cur",
                status: .delivered,
                date: DashboardStatsTestSupport.aprilDate(15),
                charged: 2_000
            ),
            DashboardStatsTestSupport.makeOrder(
                id: "prev",
                status: .delivered,
                date: Self.marchDate(15),
                charged: 1_000
            ),
        ]

        // When
        let stats = DashboardStats(
            orders: orders,
            monthlyGoal: 0,
            referenceDate: TestEnvironment.fixedNow,
            calendar: TestEnvironment.fixedCalendar()
        )

        // Then
        #expect(stats.revenue == 2_000)
        #expect(stats.revenueDelta == 1)
        #expect(stats.profitDelta == 1)
    }

    /// 驗證上月沒有任何訂單時，`revenueDelta`、`costDelta`、`profitDelta` 與 `marginDelta` 皆為 `nil`，無法比較
    @Test
    func revenueDelta_上月無資料_成長率皆為空值() {
        // Given
        let orders = [
            DashboardStatsTestSupport.makeOrder(
                id: "cur",
                status: .delivered,
                date: DashboardStatsTestSupport.aprilDate(15),
                charged: 2_000
            ),
        ]

        // When
        let stats = DashboardStats(
            orders: orders,
            monthlyGoal: 0,
            referenceDate: TestEnvironment.fixedNow,
            calendar: TestEnvironment.fixedCalendar()
        )

        // Then
        #expect(stats.revenueDelta == nil)
        #expect(stats.costDelta == nil)
        #expect(stats.profitDelta == nil)
        #expect(stats.marginDelta == nil)
    }

    /// 驗證上月獲利為負時，`profitDelta` 以上月絕對值為分母、方向看本月減上月的差額，回升時為正值
    @Test
    func profitDelta_上月獲利為負_方向以本月減上月的差額為準() {
        // Given
        let orders = [
            DashboardStatsTestSupport.makeOrder(
                id: "current",
                status: .delivered,
                date: DashboardStatsTestSupport.aprilDate(15),
                charged: 0,
                itemCost: 50
            ),
            DashboardStatsTestSupport.makeOrder(
                id: "previous",
                status: .delivered,
                date: Self.marchDate(15),
                charged: 0,
                itemCost: 100
            ),
        ]

        // When
        let stats = DashboardStats(
            orders: orders,
            monthlyGoal: 0,
            referenceDate: TestEnvironment.fixedNow,
            calendar: TestEnvironment.fixedCalendar()
        )

        // Then
        #expect(stats.profitDelta == 0.5)
    }

    // spectra-scenario: analytics-trend-comparison / A negative ratio rounds away from zero
    // spectra-scenario: analytics-trend-comparison / A ratio that terminates within ten places
    /// 驗證成長率捨入到小數十位：獲利由 300 降為 100 得 -0.6666666667，除得盡的營業額成長率維持 0.5
    @Test
    func profitDelta_成長率除不盡_捨入到小數十位() {
        // Given
        let orders = [
            DashboardStatsTestSupport.makeOrder(
                id: "current",
                status: .delivered,
                date: DashboardStatsTestSupport.aprilDate(15),
                charged: 600,
                itemCost: 500
            ),
            DashboardStatsTestSupport.makeOrder(
                id: "previous",
                status: .delivered,
                date: Self.marchDate(15),
                charged: 400,
                itemCost: 100
            ),
        ]

        // When
        let stats = DashboardStats(
            orders: orders,
            monthlyGoal: 0,
            referenceDate: TestEnvironment.fixedNow,
            calendar: TestEnvironment.fixedCalendar()
        )

        // Then
        #expect(stats.profitDelta == Decimal.literal("-0.6666666667"))
        #expect(stats.revenueDelta == Decimal.literal("0.5"))
    }

    /// 驗證本月毛利率捨入到小數十位，毛利率差由兩個已捨入的毛利率相減：0.3333333333 減 0.6666666667
    @Test
    func marginDelta_毛利率除不盡_為已捨入毛利率的差() {
        // Given
        let orders = [
            DashboardStatsTestSupport.makeOrder(
                id: "current",
                status: .delivered,
                date: DashboardStatsTestSupport.aprilDate(15),
                charged: 300,
                itemCost: 200
            ),
            DashboardStatsTestSupport.makeOrder(
                id: "previous",
                status: .delivered,
                date: Self.marchDate(15),
                charged: 300,
                itemCost: 100
            ),
        ]

        // When
        let stats = DashboardStats(
            orders: orders,
            monthlyGoal: 0,
            referenceDate: TestEnvironment.fixedNow,
            calendar: TestEnvironment.fixedCalendar()
        )

        // Then
        #expect(stats.margin == Decimal.literal("0.3333333333"))
        #expect(stats.marginDelta == Decimal.literal("-0.3333333334"))
    }
}

// MARK: - Private Method

private extension DashboardStatsComparisonTests {

    /// 取得 2026 年 3 月 (`TestEnvironment.fixedNow` 前一個月) 的指定日期，UTC 零時
    ///
    /// - Parameter day: 日期
    /// - Returns: 指定日期 UTC 零時的時間值
    static func marchDate(_ day: Int) -> Date {
        DashboardStatsTestSupport.utcDate(month: 3, day: day)
    }
}
