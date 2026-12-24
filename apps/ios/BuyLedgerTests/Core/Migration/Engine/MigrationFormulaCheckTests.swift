//
//  MigrationFormulaCheckTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/24.
//

import ComposableArchitecture
import Foundation
import SwiftData
import Testing

@testable import BuyLedger

/// 遷移引擎執行公式對照的時機、次數與紀錄的單元測試，使用真正的兩個資料庫與共用模組的公式
struct MigrationFormulaCheckTests {

    // spectra-scenario: migration-diagnostics / Reconciling equal results
    /// 驗證兩種幣別、合併訂單與比例費用的帳本在每日比對之後對照一次，沒有不符；同一天不再對照
    ///
    /// - Throws: 建立裝置、讀取共用資料庫或刪除目錄失敗時丟出錯誤
    @Test
    func perform_每日比對_以同一份快照對照公式且同一天一次() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: makeVariedRecords())
        let launch = await device.launchAfterImport()

        // When
        let mode = await launch.perform(.compareStoresDaily)
        _ = await launch.perform(.compareStoresDaily)

        // Then
        let status = try await launch.sharedStatus()
        #expect(mode == .imported)
        #expect(status.formula == makeStatistics(checkCount: 1))
        #expect(status.shadow.checkCount == 1)
        #expect(!status.issues.contains { $0.code == "formulaMismatch" })
        try await launch.terminate()
        try device.remove()
    }

    // spectra-scenario: migration-diagnostics / A formula result differs
    /// 驗證一筆訂單與所在月份的獲利兩邊不同時，各記下編號或月份與獲利，不含金額，次數只加一
    ///
    /// - Throws: 建立裝置、讀取共用資料庫或刪除目錄失敗時丟出錯誤
    /// - Note: 獲利的精確值有 42 位有效數字，`Decimal` 放不下，共用模組保留全部；SwiftData 也存不下，所以直接交給對照
    @Test
    func run_一筆訂單的獲利不同_記下編號與項目() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        let launch = await device.launchAfterImport()
        let date = Date(timeIntervalSince1970: 1_797_292_800)
        let orders: [LedgerOrder] = [
            .fixture(id: "A0001", date: date, itemCost: 600, chargedAmount: 1_000),
            .fixture(
                id: "A0002",
                date: date,
                itemCost: .literal("0.1234567890123456789012"),
                chargedAmount: .literal("12345678901234567890")
            ),
        ]

        // When
        await launch.operations.formulaCheck.run(
            on: orders.map { LegacyOrder(OrderRecord(order: $0)) }
        )

        // Then
        let status = try await launch.sharedStatus()
        #expect(status.formula == makeStatistics(checkCount: 1, mismatchCount: 1))
        #expect(
            status.issues.filter { $0.code == "formulaMismatch" } == [
                MigrationIssue(
                    code: "formulaMismatch",
                    entity: "order",
                    reference: "A0002",
                    detail: "profit"
                ),
                MigrationIssue(
                    code: "formulaMismatch",
                    entity: "",
                    reference: "2026-12",
                    detail: "profit"
                ),
            ]
        )
        try await launch.terminate()
        try device.remove()
    }

    /// 驗證一個月份的合計不同時記下月份與項目名稱，資料庫不因此重建；再對照一次只累計次數，不重複記下同一個問題
    ///
    /// - Throws: 建立裝置、讀取共用資料庫或刪除目錄失敗時丟出錯誤
    @Test
    func perform_月份的合計不同_記下月份且不重複記錄() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: makeVariedRecords())
        let probe = MonthlyFormulaProbe { orders, dates, calendar in
            var months = DashboardFormulaProbe(monthlyGoal: 0).probe
                .evaluateMonths(orders, dates, calendar)
            months[0][2] = FormulaComparison.ResultItem(name: "profit", amount: 1)
            return months
        }
        let launch = await MigrationTestLaunch(
            device.makeAssembly(monthlyFormulaProbe: probe).makeOperations()
        )
        _ = await launch.perform(.importLegacyStore)

        // When
        let mode = await launch.perform(.compareStores)
        _ = await launch.perform(.checkFormulas)

        // Then
        let status = try await launch.sharedStatus()
        #expect(mode == .imported)
        #expect(status.shadow.lastCheckOutcome == .matched)
        #expect(device.summaries.count == 1)
        #expect(status.formula == makeStatistics(checkCount: 2, mismatchCount: 2))
        #expect(
            status.issues.filter { $0.code == "formulaMismatch" } == [
                MigrationIssue(
                    code: "formulaMismatch",
                    entity: "",
                    reference: "2026-11",
                    detail: "profit"
                ),
            ]
        )
        try await launch.terminate()
        try device.remove()
    }

    /// 驗證使用者要求對照時顯示進行中，只增加對照的次數，不比對資料庫
    ///
    /// - Throws: 建立裝置、讀取共用資料庫或刪除目錄失敗時丟出錯誤
    @Test
    func perform_使用者要求對照_只對照公式() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: makeVariedRecords())
        let launch = await device.launchAfterImport()

        // When
        let mode = await launch.perform(.checkFormulas)

        // Then
        let status = try await launch.sharedStatus()
        #expect(mode == .imported)
        #expect(launch.modes.suffix(2) == [.comparing, .imported])
        #expect(launch.status.report?.ledger.status?.formula == makeStatistics(checkCount: 1))
        #expect(status.formula == makeStatistics(checkCount: 1))
        #expect(status.shadow.checkCount == 0)
        #expect(device.comparisonSummaries.isEmpty)
        try await launch.terminate()
        try device.remove()
    }

    /// 驗證匯入完成之前要求對照時不做事，也不建立共用資料庫
    ///
    /// - Throws: 建立裝置或刪除目錄失敗時丟出錯誤
    @Test
    func perform_還沒匯入就要求對照_不做事() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: makeVariedRecords())
        let launch = await device.launch(device.makeAssembly())

        // When
        let mode = await launch.perform(.checkFormulas)

        // Then
        #expect(mode == .notImported)
        #expect(launch.modes == [.notImported])
        #expect(!FileManager.default.fileExists(atPath: device.sharedDatabaseURL.path))
        try await launch.terminate()
        try device.remove()
    }

    /// 驗證沒有訂單時不算一次對照
    ///
    /// - Throws: 建立裝置、讀取共用資料庫或刪除目錄失敗時丟出錯誤
    @Test
    func perform_沒有訂單_不計對照次數() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [CategoryRecord(name: "Snacks")])
        let launch = await device.launchAfterImport()

        // When
        _ = await launch.perform(.compareStoresDaily)
        let mode = await launch.perform(.checkFormulas)

        // Then
        let status = try await launch.sharedStatus()
        #expect(mode == .imported)
        #expect(status.formula == FormulaCheckStatistics())
        #expect(status.shadow.checkCount == 1)
        try await launch.terminate()
        try device.remove()
    }

    /// 驗證資料不同而重建時，重建完才對照，次數與紀錄都留著
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test
    func perform_資料不同而重建_重建後仍對照一次() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        let launch = await device.launchAfterImport()
        try await AlignmentTestSupport.saveSharedOrders(
            [.fixture(id: "A0001", notes: "只在共用資料庫")],
            in: launch.operations.ledger.environment
        )

        // When
        _ = await launch.perform(.compareStores)

        // Then
        let status = try await launch.sharedStatus()
        #expect(status.shadow.lastCheckOutcome == .mismatched)
        #expect(device.summaries.count == 2)
        #expect(status.formula == makeStatistics(checkCount: 1))
        try await launch.terminate()
        try device.remove()
    }

    /// 驗證對照時存檔已經恢復在共用資料庫重做，月份以西曆與裝置的時區劃分，中途終止算一次沒做完
    ///
    /// - Throws: 建立裝置或刪除目錄失敗時丟出錯誤
    @Test
    func perform_對照進行中_不擋存檔且以西曆與裝置時區劃分月份() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: makeVariedRecords())
        var calendar = Calendar(identifier: .islamicCivil)
        calendar.timeZone = try #require(TimeZone(identifier: "Pacific/Auckland"))
        calendar.firstWeekday = 7
        let observations = LockIsolated<[Observation]>([])
        let coordinator = LockIsolated<LedgerWriteCoordinator?>(nil)
        let probe = MonthlyFormulaProbe { orders, dates, calendar in
            let observation = Observation(
                permission: coordinator.value?.permission,
                unfinishedCount: device.state?.unfinishedImportCount,
                calendar: calendar
            )
            observations.withValue { $0.append(observation) }
            return DashboardFormulaProbe(monthlyGoal: 0).probe
                .evaluateMonths(orders, dates, calendar)
        }
        let launch = await MigrationTestLaunch(
            device.makeAssembly(calendar: calendar, monthlyFormulaProbe: probe).makeOperations()
        )
        coordinator.setValue(launch.operations.coordinator)
        _ = await launch.perform(.importLegacyStore)

        // When
        _ = await launch.perform(.compareStores)
        _ = await launch.perform(.checkFormulas)

        // Then
        var expectedCalendar = Calendar(identifier: .gregorian)
        expectedCalendar.timeZone = calendar.timeZone
        expectedCalendar.firstWeekday = 7
        let expectedObservation = Observation(
            permission: .shadow,
            unfinishedCount: 1,
            calendar: expectedCalendar
        )
        #expect(observations.value == [expectedObservation, expectedObservation])
        #expect(try await launch.sharedStatus().formula == makeStatistics(checkCount: 2))
        #expect(device.state?.unfinishedImportCount == 0)
        try await launch.terminate()
        try device.remove()
    }

    /// 驗證讀不出 SwiftData 時不計次數，顯示需要處理
    ///
    /// - Throws: 建立裝置、讀取共用資料庫或刪除目錄失敗時丟出錯誤
    @Test
    func perform_讀不出訂單_不計次數並顯示需要處理() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: makeVariedRecords())
        try await device.launchAfterImport().terminate()
        let database = LegacyDatabaseSpy(device.makeDatabase(), failsAfterFirstRead: true)
        let launch = await device.launch(device.makeAssembly(database: database))
        _ = await launch.perform(.refreshReport)
        try #require(database.readCount >= 1)

        // When
        let mode = await launch.perform(.checkFormulas)

        // Then
        #expect(mode == .needsAttention(.legacyStoreUnavailable))
        #expect(try await launch.sharedStatus().formula == FormulaCheckStatistics())
        try await launch.terminate()
        try device.remove()
    }
}

// MARK: - Nested Types

private extension MigrationFormulaCheckTests {

    /// 對照各月份合計的當下看到的狀況
    struct Observation: Equatable, Sendable {

        /// 之後的寫入要不要在共用資料庫重做
        let permission: WritePermission?

        /// 狀態檔記著沒做完的次數
        let unfinishedCount: Int?

        /// 劃分月份的曆法
        let calendar: Calendar
    }
}

// MARK: - Private Method

private extension MigrationFormulaCheckTests {

    /// 建立預期的對照統計，時間是測試裝置的啟動時間
    ///
    /// - Parameters:
    ///   - checkCount: 對照的次數
    ///   - mismatchCount: 不符的次數
    /// - Returns: 對照的統計
    func makeStatistics(checkCount: Int, mismatchCount: Int = 0) -> FormulaCheckStatistics {
        FormulaCheckStatistics(
            checkCount: checkCount,
            mismatchCount: mismatchCount,
            lastCheckAt: EpochMilliseconds(MigrationTestDevice.launchTime)
        )
    }

    /// 建立兩種幣別、合併訂單與比例費用的訂單，分在 2026 年 11 月與 12 月
    ///
    /// - Returns: 還沒寫入資料庫的紀錄
    func makeVariedRecords() -> [OrderRecord] {
        let novemberDate = Date(timeIntervalSince1970: 1_794_700_800)
        let decemberDate = Date(timeIntervalSince1970: 1_797_292_800)
        let orders: [LedgerOrder] = [
            .fixture(
                id: "A0001",
                currency: .jpy,
                date: novemberDate,
                itemCost: 600,
                chargedAmount: 1_000
            ),
            .fixture(id: "A0002", status: .merged, date: decemberDate, chargedAmount: 700),
            .fixture(
                id: "M0001",
                date: decemberDate,
                itemCost: 500,
                chargedAmount: 1_700,
                mergedSourceIDs: ["A0002"],
                feeEntries: [.fixture(value: .literal("0.015"))]
            ),
        ]
        return orders.map { OrderRecord(order: $0) }
    }
}
