//
//  MonthlyFormulaProbeTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/24.
//

import BuyLedgerShared
import BuyLedgerSharedMigration
import Foundation
import Testing

@testable import BuyLedger

/// `MonthlyFormulaProbe` 的單元測試，共用模組端是真的公式，App 端以手算的結果代替
struct MonthlyFormulaProbeTests {

    /// 驗證以台北時區劃分月份，手算的兩個月和共用模組相同
    ///
    /// - Throws: 建立資料或共用物件失敗時丟出錯誤
    @Test
    func mismatches_台北時區的手算結果_兩個月都相同() async throws {
        try await SharedLedgerTestSupport.withLedger { environment in
            // Given
            let orders = try makeOrders()
            let calendar = try makeCalendar(timeZoneIdentifier: "Asia/Taipei")
            let probe = MonthlyFormulaProbe { _, _, _ in
                [
                    makeItems([1_000, 600, 400, .literal("0.4")]),
                    makeItems([2_000, 500, 1_500, .literal("0.75")]),
                ]
            }

            // When
            let mismatches = probe.mismatches(
                in: orders,
                calendar: calendar,
                reconciliation: KotlinReference(environment.object.formulaReconciliation())
            )

            // Then
            #expect(mismatches == [])
        }
    }

    /// 驗證同樣的訂單以洛杉磯時區劃分時都在一月，手算的合計和共用模組相同
    ///
    /// - Throws: 建立資料或共用物件失敗時丟出錯誤
    @Test
    func mismatches_洛杉磯時區的手算結果_合計在同一個月() async throws {
        try await SharedLedgerTestSupport.withLedger { environment in
            // Given
            let orders = try makeOrders()
            let calendar = try makeCalendar(timeZoneIdentifier: "America/Los_Angeles")
            // 獲利 1900 / 營業額 3000 = 0.63333…
            let probe = MonthlyFormulaProbe { _, _, _ in
                [makeItems([3_000, 1_100, 1_900, .literal("0.6333333333")])]
            }

            // When
            let mismatches = probe.mismatches(
                in: orders,
                calendar: calendar,
                reconciliation: KotlinReference(environment.object.formulaReconciliation())
            )

            // Then
            #expect(mismatches == [])
        }
    }

    /// 驗證 App 端算錯一項時，只記錄那個月份與項目名稱，月份一律寫西元年
    ///
    /// - Parameter identifier: 劃分月份的曆法，年份的算法不同，月份的起訖相同
    /// - Throws: 建立資料或共用物件失敗時丟出錯誤
    @Test(arguments: [Calendar.Identifier.gregorian, .buddhist, .republicOfChina])
    func mismatches_一項結果錯誤_只記錄月份與項目名稱(identifier: Calendar.Identifier) async throws {
        try await SharedLedgerTestSupport.withLedger { environment in
            // Given
            let orders = try makeOrders()
            let calendar = try makeCalendar(
                identifier: identifier,
                timeZoneIdentifier: "Asia/Taipei"
            )
            let probe = MonthlyFormulaProbe { _, _, _ in
                [
                    makeItems([1_000, 600, 400, .literal("0.4")]),
                    makeItems([2_000, 500, 1_501, .literal("0.75")]),
                ]
            }

            // When
            let mismatches = probe.mismatches(
                in: orders,
                calendar: calendar,
                reconciliation: KotlinReference(environment.object.formulaReconciliation())
            )

            // Then
            let findings = mismatches.map(\.finding)
            #expect(findings.map(\.code) == ["formulaMismatch"])
            #expect(findings.map(\.entity) == [""])
            #expect(findings.map(\.reference) == ["2026-02"])
            #expect(findings.map(\.detail) == ["profit"])
        }
    }

    /// 驗證 App 端少算一個月時，那個月的每一項都列為不同
    ///
    /// - Throws: 建立資料或共用物件失敗時丟出錯誤
    @Test
    func mismatches_少算一個月_列出那個月的每一項() async throws {
        try await SharedLedgerTestSupport.withLedger { environment in
            // Given
            let orders = try makeOrders()
            let calendar = try makeCalendar(timeZoneIdentifier: "Asia/Taipei")
            let probe = MonthlyFormulaProbe { _, _, _ in
                [makeItems([1_000, 600, 400, .literal("0.4")])]
            }

            // When
            let mismatches = probe.mismatches(
                in: orders,
                calendar: calendar,
                reconciliation: KotlinReference(environment.object.formulaReconciliation())
            )

            // Then
            #expect(mismatches.map(\.subject) == [.month(text: "2026-02")])
            #expect(
                mismatches.map(\.itemNames) == [
                    [
                        "revenue.missingInApp",
                        "cost.missingInApp",
                        "profit.missingInApp",
                        "margin.missingInApp",
                    ],
                ]
            )
        }
    }

    /// 驗證有一筆訂單無法計算或轉換時只記錄一次原因，不逐月重複
    ///
    /// - Throws: 建立資料或共用物件失敗時丟出錯誤
    @Test
    func mismatches_有無法計算的訂單_只記錄一次原因() async throws {
        try await SharedLedgerTestSupport.withLedger { environment in
            // Given
            let reconciliation = KotlinReference(environment.object.formulaReconciliation())
            let calendar = try makeCalendar(timeZoneIdentifier: "Asia/Taipei")
            let probe = MonthlyFormulaProbe { _, _, _ in [] }
            var uncomputableOrders = try makeOrders()
            uncomputableOrders[1].chargedAmount = .nan
            var unconvertibleOrders = try makeOrders()
            unconvertibleOrders[1].paymentReceiptStatus = "unknown"

            // When
            let uncomputable = probe.mismatches(
                in: uncomputableOrders,
                calendar: calendar,
                reconciliation: reconciliation
            )
            let unconvertible = probe.mismatches(
                in: unconvertibleOrders,
                calendar: calendar,
                reconciliation: reconciliation
            )

            // Then
            #expect(uncomputable.map(\.subject) == [.allMonths])
            #expect(uncomputable.map(\.itemNames) == [["sharedFailed.dataCorruption"]])
            #expect(unconvertible.map(\.subject) == [.allMonths])
            #expect(
                unconvertible.map(\.itemNames)
                    == [["unconvertible.unreadableValue.paymentReceiptStatus"]]
            )
        }
    }

    /// 驗證沒有訂單時不計算任何月份
    ///
    /// - Throws: 建立資料或共用物件失敗時丟出錯誤
    @Test
    func mismatches_沒有訂單_不計算並回傳空的結果() async throws {
        try await SharedLedgerTestSupport.withLedger { environment in
            // Given
            let calendar = try makeCalendar(timeZoneIdentifier: "Asia/Taipei")
            let probe = MonthlyFormulaProbe { _, _, _ in
                Issue.record("沒有訂單卻計算了月份")
                return []
            }

            // When
            let mismatches = probe.mismatches(
                in: [],
                calendar: calendar,
                reconciliation: KotlinReference(environment.object.formulaReconciliation())
            )

            // Then
            #expect(mismatches == [])
        }
    }
}

// MARK: - Private Method

private extension MonthlyFormulaProbeTests {

    /// 建立兩筆訂單，第一筆在台北是二月一日凌晨，在洛杉磯是一月三十一日上午
    ///
    /// - Returns: 快照的訂單，由新到舊
    /// - Throws: 日期無法解析時丟出錯誤
    func makeOrders() throws -> [LegacyOrder] {
        let orders: [LedgerOrder] = [
            .fixture(
                id: "A0002",
                date: try Date("2026-01-31T17:00:00Z", strategy: .iso8601),
                itemCost: 500,
                chargedAmount: 2_000
            ),
            .fixture(
                id: "A0001",
                date: try Date("2026-01-15T04:00:00Z", strategy: .iso8601),
                itemCost: 600,
                chargedAmount: 1_000
            ),
        ]
        return orders.map { LegacyOrder(OrderRecord(order: $0)) }
    }

    /// 建立指定時區的曆法
    ///
    /// - Parameters:
    ///   - identifier: 曆法的種類，預設為西曆
    ///   - timeZoneIdentifier: 時區的識別碼
    /// - Returns: 曆法
    /// - Throws: 時區不存在時丟出錯誤
    func makeCalendar(
        identifier: Calendar.Identifier = .gregorian,
        timeZoneIdentifier: String
    ) throws -> Calendar {
        var calendar = Calendar(identifier: identifier)
        calendar.timeZone = try #require(TimeZone(identifier: timeZoneIdentifier))
        return calendar
    }

    /// 建立一個月份的四項結果
    ///
    /// - Parameter amounts: 依序是營業額、成本、獲利與毛利率
    /// - Returns: 四項結果，名稱和共用模組相同
    func makeItems(_ amounts: [Decimal]) -> [FormulaComparison.ResultItem] {
        zip(["revenue", "cost", "profit", "margin"], amounts).map { name, amount in
            FormulaComparison.ResultItem(name: name, amount: amount)
        }
    }
}
