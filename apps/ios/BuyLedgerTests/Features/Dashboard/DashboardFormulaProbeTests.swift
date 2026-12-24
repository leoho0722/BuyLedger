//
//  DashboardFormulaProbeTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/24.
//

import BuyLedgerShared
import Foundation
import Testing

@testable import BuyLedger

/// `DashboardFormulaProbe` 的單元測試，確認總覽頁的統計等於手算結果，也和共用模組的公式相同
struct DashboardFormulaProbeTests {

    /// 驗證各月份的四項結果等於手算的數值，設定月目標不影響
    ///
    /// - Parameter monthlyGoal: 月度淨獲利目標
    @Test(arguments: [Decimal(0), 50_000])
    func evaluateMonths_任何月目標_等於手算的四項結果(monthlyGoal: Decimal) {
        // Given
        let probe = DashboardFormulaProbe(monthlyGoal: monthlyGoal).probe
        let referenceDates = [
            DashboardStatsTestSupport.utcDate(month: 1, day: 1),
            DashboardStatsTestSupport.utcDate(month: 2, day: 1),
        ]
        // 一月：合併來源不計，營業額 1000 + 2000，成本 600 + 500 + 2000 * 0.03 = 1160
        // 二月：營業額 500，成本 800
        let orders: [LedgerOrder] = [
            .fixture(
                id: "A0001",
                date: DashboardStatsTestSupport.utcDate(month: 1, day: 5),
                itemCost: 600,
                chargedAmount: 1_000
            ),
            .fixture(
                id: "A0002",
                status: .merged,
                date: DashboardStatsTestSupport.utcDate(month: 1, day: 6),
                chargedAmount: 700
            ),
            .fixture(
                id: "M0001",
                date: DashboardStatsTestSupport.utcDate(month: 1, day: 31, hour: 23),
                itemCost: 500,
                chargedAmount: 2_000,
                mergedSourceIDs: ["A0002"],
                feeEntries: [.fixture(value: .literal("0.03"))]
            ),
            .fixture(
                id: "A0003",
                date: DashboardStatsTestSupport.utcDate(month: 2, day: 1),
                itemCost: 800,
                chargedAmount: 500
            ),
        ]

        // When
        let months = probe.evaluateMonths(orders, referenceDates, TestEnvironment.fixedCalendar())

        // Then
        let results = months.map { items in
            items.map { item in
                "\(item.name)=\(item.text)"
            }
        }
        #expect(
            results == [
                ["revenue=3000", "cost=1160", "profit=1840", "margin=0.6133333333"],
                ["revenue=500", "cost=800", "profit=-300", "margin=-0.6"],
            ]
        )
    }

    // spectra-scenario: migration-diagnostics / Reconciling equal results
    /// 驗證兩種幣別、合併訂單、比例費用與月份邊界的訂單，每一筆與每一個月的結果兩邊都相同
    ///
    /// - Parameter timeZoneIdentifier: 劃分月份的時區
    /// - Throws: 建立資料或共用物件失敗時丟出錯誤
    @Test(arguments: ["Asia/Taipei", "America/Los_Angeles"])
    func mismatches_跨月與月份邊界的訂單_兩邊相同(timeZoneIdentifier: String) async throws {
        try await SharedLedgerTestSupport.withLedger { environment in
            // Given
            let reconciliation = KotlinReference(environment.object.formulaReconciliation())
            let orders = try makeBoundaryOrders()
            var calendar = Calendar(identifier: .gregorian)
            calendar.timeZone = try #require(TimeZone(identifier: timeZoneIdentifier))

            // When
            let orderMismatches = FormulaComparison(reconciliation: reconciliation)
                .mismatches(in: orders)
            let monthMismatches = DashboardFormulaProbe(monthlyGoal: 50_000).probe.mismatches(
                in: orders,
                calendar: calendar,
                reconciliation: reconciliation
            )

            // Then
            #expect(orderMismatches == [])
            #expect(monthMismatches == [])
        }
    }
}

// MARK: - Private Method

private extension DashboardFormulaProbeTests {

    /// 建立日期落在台北與洛杉磯月份邊界兩側的訂單
    ///
    /// - Returns: 快照的訂單
    /// - Throws: 日期無法解析時丟出錯誤
    func makeBoundaryOrders() throws -> [LegacyOrder] {
        let feeEntries = [
            OrderFeeEntry.fixture(rateBase: .foreignCardPayment, value: .literal("0.015")),
            OrderFeeEntry.fixture(rounding: .roundHalfUp, value: .literal("0.055")),
            OrderFeeEntry.fixture(calculation: .fixedAmount, value: 35),
        ]
        // 台北的一月最後一秒與二月第一秒
        let taipeiJanuaryEnd = try Date("2026-01-31T15:59:59Z", strategy: .iso8601)
        let taipeiFebruaryStart = try Date("2026-01-31T16:00:00Z", strategy: .iso8601)
        // 台北的二月結束前不到一毫秒
        let taipeiFebruaryEnd = try Date("2026-02-28T16:00:00Z", strategy: .iso8601)
            .addingTimeInterval(-0.000_5)
        // 洛杉磯的二月最後一秒與三月第一秒，四月第一秒在日光節約時間
        let losAngelesFebruaryEnd = try Date("2026-03-01T07:59:59Z", strategy: .iso8601)
        let losAngelesMarchStart = try Date("2026-03-01T08:00:00Z", strategy: .iso8601)
        let losAngelesAprilStart = try Date("2026-04-01T07:00:00Z", strategy: .iso8601)

        let orders: [LedgerOrder] = [
            .fixture(
                id: "A0001",
                currency: .jpy,
                date: taipeiJanuaryEnd,
                itemCost: .literal("1234.56"),
                internationalShipping: .literal("180.5"),
                foreignDomesticShipping: .literal("43.21"),
                chargedAmount: 3_199,
                feeEntries: feeEntries
            ),
            .fixture(
                id: "A0002",
                status: .merged,
                currency: .krw,
                date: taipeiJanuaryEnd,
                chargedAmount: 700
            ),
            .fixture(
                id: "M0001",
                status: .delivered,
                currency: .krw,
                date: taipeiFebruaryStart,
                itemCost: 900,
                chargedAmount: 1_700,
                cardlessDeductionAmount: 150,
                cardlessSupplementAmount: 50,
                mergedSourceIDs: ["A0002"],
                feeEntries: feeEntries
            ),
            .fixture(
                id: "A0003",
                date: taipeiFebruaryEnd,
                itemCost: 200,
                chargedAmount: 300
            ),
            .fixture(id: "A0004", date: losAngelesFebruaryEnd, itemCost: 500),
            .fixture(
                id: "A0005",
                date: losAngelesMarchStart,
                itemCost: 800,
                chargedAmount: 500
            ),
            .fixture(
                id: "A0006",
                date: losAngelesAprilStart,
                itemCost: 100,
                chargedAmount: 900
            ),
        ]
        return orders.map { LegacyOrder(OrderRecord(order: $0)) }
    }
}
