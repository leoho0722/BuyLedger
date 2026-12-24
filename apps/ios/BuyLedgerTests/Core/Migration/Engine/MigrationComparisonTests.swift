//
//  MigrationComparisonTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/24.
//

import BuyLedgerShared
import ComposableArchitecture
import Foundation
import SwiftData
import Testing

@testable import BuyLedger

/// 比對的時機、結果與次數的單元測試，使用真正的兩個資料庫與狀態檔
struct MigrationComparisonTests {

    // MARK: - Properties

    /// 比對之前的疑點與兩邊的資料是否相同，涵蓋每一種組合
    private static let resultCases = [
        ResultCase(isDataEqual: true, expectedOutcome: .matched),
        ResultCase(suspectedWrite: .unknown, isDataEqual: true, expectedOutcome: .matched),
        ResultCase(
            suspectedWrite: .different(writeDifference),
            isDataEqual: true,
            expectedOutcome: .resultMismatched,
            expectedMismatchCount: 1
        ),
        ResultCase(isDataEqual: false, expectedOutcome: .mismatched, expectedMismatchCount: 1),
        ResultCase(
            suspectedWrite: .unknown,
            isDataEqual: false,
            expectedOutcome: .queueLost,
            expectedQueueLostCount: 1
        ),
        ResultCase(
            suspectedWrite: .different(writeDifference),
            isDataEqual: false,
            expectedOutcome: .mismatched,
            expectedMismatchCount: 1
        ),
    ]

    /// 重做時欄位不同的結果
    private static let writeDifference = ReturnedContentDifference(
        legacyCode: "succeeded",
        sharedCode: "succeeded",
        fieldNames: ["name"]
    )

    // spectra-scenario: shadow-dual-write / Recovering from a mismatch
    /// 驗證依比對之前的疑點與兩邊是否相同記下次數，只有資料不同才重建，之後的寫入都繼續重做
    ///
    /// - Parameter resultCase: 疑點、兩邊是否相同與預期的次數
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test(arguments: MigrationComparisonTests.resultCases)
    func perform_各種疑點與差異_依分類表計數並決定重建(resultCase: ResultCase) async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        let launch = await device.launchAfterImport()
        if let suspectedWrite = resultCase.suspectedWrite {
            await launch.operations.coordinator.write(
                primary: {},
                secondary: { suspectedWrite },
                onUnknownOutcome: {}
            )
            await launch.operations.coordinator.waitUntilIdle()
        }
        if !resultCase.isDataEqual {
            try await AlignmentTestSupport.saveSharedOrders(
                [.fixture(id: "A0001", notes: "只在共用資料庫")],
                in: launch.operations.ledger.environment
            )
        }

        // When
        let mode = await launch.perform(.compareStores)

        // Then
        let shadow = try await launch.sharedStatus().shadow
        #expect(mode == .imported)
        #expect(shadow.lastCheckOutcome == resultCase.expectedOutcome)
        #expect(shadow.checkCount == 1)
        #expect(shadow.mismatchCount == resultCase.expectedMismatchCount)
        #expect(shadow.queueLostCount == resultCase.expectedQueueLostCount)
        #expect(shadow.lastCheckAt == EpochMilliseconds(MigrationTestDevice.launchTime))
        #expect(device.summaries.count == (resultCase.isDataEqual ? 1 : 2))
        #expect(launch.operations.coordinator.suspicion == nil)
        #expect(launch.operations.coordinator.permission == .shadow)
        #expect(try await launch.sharedChecksum() == device.legacyChecksum())
        try await launch.terminate()
        try device.remove()
    }

    // spectra-scenario: shadow-dual-write / No comparison twice on the same day
    // spectra-scenario: shadow-dual-write / The app stays open past midnight
    /// 驗證同一次啟動中，裝置時區的同一天只自動比對一次，跨日之後再比對
    ///
    /// - Throws: 建立裝置、讀取共用資料庫或刪除目錄失敗時丟出錯誤
    @Test
    func perform_同一天與跨日的每日比對_一天只比對一次() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        // 台北時間 2026-12-24 23:59，UTC 仍是同一天的 15:59
        let time = try #require(ISO8601DateFormatter().date(from: "2026-12-24T15:59:00Z"))
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: "Asia/Taipei"))
        let currentTime = LockIsolated(time)
        let launch = await MigrationTestLaunch(
            device.makeAssembly(at: time, calendar: calendar)
                .makeOperations()
                .replacing(now: { currentTime.value })
        )
        _ = await launch.perform(.importLegacyStore)
        var checkCounts: [Int] = []

        // When
        for elapsedSeconds in [0, 59, 60] {
            currentTime.setValue(time.addingTimeInterval(TimeInterval(elapsedSeconds)))
            _ = await launch.perform(.compareStoresDaily)
            checkCounts.append(try await launch.sharedStatus().shadow.checkCount)
        }

        // Then
        #expect(checkCounts == [1, 1, 2])
        try await launch.terminate()
        try device.remove()
    }

    /// 驗證同一天已經比對過，兩邊可能不同時仍然再比對
    ///
    /// - Throws: 建立裝置、讀取共用資料庫或刪除目錄失敗時丟出錯誤
    @Test
    func perform_同一天有寫入結果不明_再比對一次() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        let launch = await device.launchAfterImport()
        _ = await launch.perform(.compareStoresDaily)
        await launch.operations.coordinator.write(
            primary: {},
            secondary: { .unknown },
            onUnknownOutcome: {}
        )
        await launch.operations.coordinator.waitUntilIdle()

        // When
        _ = await launch.perform(.compareStoresDaily)

        // Then
        #expect(try await launch.sharedStatus().shadow.checkCount == 2)
        #expect(launch.operations.coordinator.suspicion == nil)
        try await launch.terminate()
        try device.remove()
    }

    // spectra-scenario: shadow-dual-write / A read returns different content
    /// 驗證共用資料庫的讀取少一筆訂單時，記下讀取的名稱與那一筆的編號，不重建
    ///
    /// - Throws: 建立裝置、讀取共用資料庫或刪除目錄失敗時丟出錯誤
    @Test
    func perform_讀取少一筆訂單_記下編號且不重建() async throws {
        // Given
        let device = try MigrationTestDevice(
            inserting: [
                MigrationTestDevice.makeOrderRecord(),
                MigrationTestDevice.makeOrderRecord(id: "A0002"),
            ]
        )

        // When
        let status = try await compareAfterImport(on: device) { orders in
            orders.filter { $0.id != "A0002" }
        }

        // Then
        let detail = "fetchOrders source=succeeded shared=succeeded fields="
        #expect(status.issues.map(\.code) == ["shadowReadMismatch"])
        #expect(status.issues.map(\.entity) == ["order"])
        #expect(status.issues.map(\.reference) == ["A0002"])
        #expect(status.issues.allSatisfy { $0.detail.hasPrefix(detail) })
        #expect(status.shadow.lastCheckOutcome == .resultMismatched)
        #expect(status.shadow.mismatchCount == 1)
        #expect(device.summaries.count == 1)
        try device.remove()
    }

    // spectra-scenario: shadow-dual-write / A read differs while the data is equal
    /// 驗證共用資料庫的讀取只有順序不同時，不符次數加一而不重建
    ///
    /// - Throws: 建立裝置、讀取共用資料庫或刪除目錄失敗時丟出錯誤
    @Test
    func perform_讀取的順序不同_不符次數加一且不重建() async throws {
        // Given
        let device = try MigrationTestDevice(
            inserting: [
                MigrationTestDevice.makeOrderRecord(),
                MigrationTestDevice.makeOrderRecord(id: "A0002"),
            ]
        )

        // When
        let status = try await compareAfterImport(on: device) { $0.reversed() }

        // Then
        #expect(status.issues.map(\.code) == ["shadowReadMismatch"])
        #expect(status.issues.map(\.reference) == [""])
        #expect(status.shadow.mismatchCount == 1)
        #expect(status.recordCounts[.order] == 2)
        #expect(device.summaries.count == 1)
        try device.remove()
    }

    // spectra-scenario: shadow-dual-write / Comparisons keep terminating the app
    // spectra-scenario: legacy-store-import / Repeated interruptions stop automatic retries
    /// 驗證連續五次比對都沒有結束之後，主內容照樣出現，只寫 SwiftData 且不自動比對，重新檢查才恢復
    ///
    /// - Throws: 建立裝置、讀取共用資料庫或刪除目錄失敗時丟出錯誤
    @Test
    func perform_連續五次比對中斷_重新檢查才再比對() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        try await device.launchAfterImport().terminate()
        var modes: [MigrationMode] = []
        for _ in 1...5 {
            let launch = await device.launch(device.makeAssembly())
            modes.append(launch.preparedMode)
            // 只記下開始就結束這次啟動，等同比對中途被終止
            try launch.operations.stateStore.recordImportStart()
            try await launch.terminate()
        }
        let launch = await device.launch(device.makeAssembly())

        // When
        let importMode = await launch.perform(.importLegacyStore)
        let comparisonMode = await launch.perform(.compareStoresDaily)
        let automaticCheckCount = try await launch.sharedStatus().shadow.checkCount
        let permission = launch.operations.coordinator.permission
        let recheckedMode = await launch.perform(.recheck)

        // Then
        #expect(modes == Array(repeating: .imported, count: 5))
        #expect(launch.preparedMode == .needsAttention(.repeatedInterruptions))
        #expect(launch.status.gate == .ready)
        #expect(importMode == .needsAttention(.repeatedInterruptions))
        #expect(comparisonMode == .needsAttention(.repeatedInterruptions))
        #expect(automaticCheckCount == 0)
        #expect(permission == .primaryOnly)
        #expect(recheckedMode == .imported)
        #expect(try await launch.sharedStatus().shadow.checkCount == 1)
        #expect(launch.operations.coordinator.permission == .shadow)
        #expect(device.summaries.count == 1)
        try await launch.terminate()
        try device.remove()
    }

    /// 驗證比對途中狀態檔已經計入一次，結束後清除，自動比對不會愈來愈接近上限
    ///
    /// - Throws: 建立裝置、讀取共用資料庫或刪除目錄失敗時丟出錯誤
    @Test
    func perform_比對進行中_狀態檔已計入一次() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        try await device.launchAfterImport().terminate()
        let accessDuringComparison = LockIsolated<MigrationStateStore.Access?>(nil)
        // 第一次讀取是啟動時計算訂單筆數
        let database = LegacyDatabaseSpy(device.makeDatabase(), observedRead: 2) {
            accessDuringComparison.setValue(device.stateAccess)
        }
        let launch = await device.launch(device.makeAssembly(database: database))

        // When
        let mode = await launch.perform(.compareStores)

        // Then
        let idleState = MigrationState(
            primaryStore: .swiftData,
            writerBuild: "2.7.0 (1)",
            hasUnlandedSharedData: false
        )
        var comparingState = idleState
        comparingState.unfinishedImportCount = 1
        #expect(mode == .imported)
        #expect(launch.modes == [.notImported, .imported, .comparing, .imported])
        #expect(accessDuringComparison.value == .established(comparingState))
        #expect(device.stateAccess == .established(idleState))
        try await launch.terminate()
        try device.remove()
    }

    /// 驗證比對途中讀不出 SwiftData 時需要處理，不重建也不計數，重做的許可和比對之前相同
    ///
    /// - Parameter hasSuspicion: 比對之前是否已經有疑點，這時還沒有開始重做寫入
    /// - Throws: 建立裝置、讀取共用資料庫或刪除目錄失敗時丟出錯誤
    @Test(arguments: [false, true])
    func perform_比對時讀不出SwiftData_不重建且恢復許可(hasSuspicion: Bool) async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        let firstLaunch = await device.launchAfterImport()
        if hasSuspicion {
            await firstLaunch.operations.coordinator.write(
                primary: {},
                secondary: { .unknown },
                onUnknownOutcome: {}
            )
            await firstLaunch.operations.coordinator.waitUntilIdle()
        }
        try await firstLaunch.terminate()
        // 啟動時計算訂單筆數與比對的第一次讀取都成功
        let database = LegacyDatabaseSpy(device.makeDatabase(), failingFromRead: 3)
        let launch = await device.launch(device.makeAssembly(database: database))

        // When
        let mode = hasSuspicion ? launch.preparedMode : await launch.perform(.compareStores)

        // Then
        #expect(mode == .needsAttention(.legacyStoreUnavailable))
        #expect(launch.status.gate == .ready)
        #expect(launch.operations.coordinator.permission == (hasSuspicion ? .primaryOnly : .shadow))
        #expect(launch.operations.coordinator.suspicion == (hasSuspicion ? .lostWrites : nil))
        #expect(try await launch.sharedStatus().shadow.checkCount == 0)
        #expect(device.allSummaries.count == 1)
        try await launch.terminate()
        try device.remove()
    }

    /// 驗證結果沒有記進共用資料庫時保留疑點，下次才會再比對
    ///
    /// - Throws: 建立裝置、修改共用資料庫或刪除目錄失敗時丟出錯誤
    @Test
    func perform_相同的結果沒有記下_保留疑點() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        let launch = await device.launchAfterImport()
        await launch.operations.coordinator.write(
            primary: {},
            secondary: { .unknown },
            onUnknownOutcome: {}
        )
        await launch.operations.coordinator.waitUntilIdle()
        try device.rejectComparisonRecords()

        // When
        let mode = await launch.perform(.compareStores)

        // Then
        #expect(mode == .imported)
        #expect(launch.operations.coordinator.suspicion == .lostWrites)
        #expect(launch.operations.coordinator.permission == .shadow)
        #expect(try await launch.sharedStatus().shadow.checkCount == 0)
        try await launch.terminate()
        try device.remove()
    }
}

// MARK: - Nested Types

extension MigrationComparisonTests {

    /// 比對之前的狀況與預期的紀錄
    struct ResultCase: Sendable {

        /// 比對之前最後一筆寫入的重做結果，`nil` 時沒有疑點
        var suspectedWrite: MirroredWriteOutcome?

        /// 兩邊的資料是否相同
        let isDataEqual: Bool

        /// 預期記下的結果
        let expectedOutcome: ComparisonOutcome

        /// 預期的不符次數
        var expectedMismatchCount = 0

        /// 預期的佇列遺失次數
        var expectedQueueLostCount = 0
    }
}

// MARK: - Private Method

private extension MigrationComparisonTests {

    /// 匯入後以會改變讀取結果的共用資料庫比對一次
    ///
    /// - Parameters:
    ///   - device: 還沒匯入的裝置
    ///   - transform: 改變共用資料庫讀出的訂單
    /// - Returns: 比對後的遷移狀態
    /// - Throws: 讀取或關閉共用資料庫失敗時丟出錯誤
    func compareAfterImport(
        on device: MigrationTestDevice,
        changingSharedOrders transform: @escaping @Sendable ([LedgerOrder]) -> [LedgerOrder]
    ) async throws -> SharedLedgerStatus {
        let operations = device.makeAssembly().makeOperations()
        let sharedOrders = SharedOrderAdapter(
            environment: operations.ledger.environment,
            makeUUID: { UUID() }
        ).service
        var changedOrders = sharedOrders
        changedOrders.fetchOrders = { () async throws(PersistenceError) -> [LedgerOrder] in
            transform(try await sharedOrders.fetchOrders())
        }
        let mirror = OrderMirror(
            pair: MirroredPair(
                legacy: .swiftData(database: device.makeDatabase()),
                shared: changedOrders,
                mirroring: LedgerMirroring(
                    coordinator: operations.coordinator,
                    environment: operations.ledger.environment,
                    recordWrite: { _, _ in },
                    requestPhotoRepair: { _ in }
                )
            )
        )
        let launch = await MigrationTestLaunch(operations.replacing(readProbes: mirror.readProbes))
        _ = await launch.perform(.importLegacyStore)
        #expect(await launch.perform(.compareStores) == .imported)
        let status = try await launch.sharedStatus()
        try await launch.terminate()
        return status
    }
}
