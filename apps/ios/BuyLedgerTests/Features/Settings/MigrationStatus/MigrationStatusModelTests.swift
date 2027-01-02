//
//  MigrationStatusModelTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerShared
import Foundation
import Testing

@testable import BuyLedger

/// `MigrationStatusModel` 的單元測試，涵蓋接收引擎的狀態與重新檢查送出的工作
///
/// - Note: 等待的狀態或工作一直沒有出現時不會停止等待，以時間上限讓測試失敗
@MainActor
@Suite(.timeLimit(.hangLimit))
struct MigrationStatusModelTests {

    // MARK: - Properties

    /// 觀察內容改變的等待方式
    private let observationSupport = ObservationTestSupport()

    /// 驗證開始接收後要求重新讀出內容一次，並依序顯示引擎的每個狀態
    @Test("開始接收後要求內容一次並顯示每個狀態")
    func observe_引擎的狀態改變_要求內容並顯示每個狀態() async {
        // Given
        let engine = MockMigrationService(status: MigrationStatus(gate: .ready))
        let model = makeModel(engine.service)
        let importing = MigrationStatusViewState(mode: .importing)
        let switched = MigrationStatusViewState(mode: .sharedPrimary)

        // When
        let observation = Task { await model.observe() }
        engine.update(gate: .ready, mode: .importing)
        await observationSupport.wait { model.viewState == importing }
        engine.update(gate: .ready, mode: .sharedPrimary)
        await observationSupport.wait { model.viewState == switched }
        observation.cancel()
        await observation.value

        // Then
        #expect(engine.requests == [.refreshReport])
    }

    // spectra-scenario: primary-store-switch / Opening the status screen from the blocking screen
    /// 驗證從阻擋畫面打開時保留阻擋原因，引擎換成別的原因時跟著改變
    @Test("從阻擋畫面打開時顯示引擎目前的阻擋原因")
    func observe_由阻擋畫面打開_顯示引擎目前的阻擋原因() async {
        // Given
        let openedReason = LaunchBlockReason.switchNotCompleted(.insufficientSpace)
        let laterReason = LaunchBlockReason.switchNotCompleted(.repeatedFailures)
        let engine = MockMigrationService(
            status: MigrationStatus(
                gate: .blocked(LaunchBlock(reason: openedReason)),
                mode: .needsAttention(.insufficientSpace),
                report: MigrationReport(legacyRecordCounts: nil, ledger: .missing)
            )
        )
        let model = makeModel(
            engine.service,
            viewState: MigrationStatusViewState(openedFrom: openedReason)
        )

        // When
        let initialReason = model.viewState.blockReason
        let observation = Task { await model.observe() }
        await observationSupport.wait { model.viewState.report != nil }
        let receivedReason = model.viewState.blockReason
        engine.update(
            gate: .blocked(LaunchBlock(reason: laterReason)),
            mode: .needsAttention(.repeatedFailures)
        )
        await observationSupport.wait { model.viewState.blockReason == laterReason }
        observation.cancel()
        await observation.value

        // Then
        #expect(initialReason == openedReason)
        #expect(receivedReason == openedReason)
        #expect(model.viewState.mode == .needsAttention(.repeatedFailures))
        #expect(engine.requests == [.refreshReport])
    }

    /// 驗證兩個視窗都在顯示時，關掉其中一個，另一個仍然收到之後的狀態
    @Test("兩個視窗關掉其中一個時另一個繼續收到狀態")
    func observe_兩個視窗關掉其中一個_另一個繼續收到狀態() async {
        // Given
        let engine = MockMigrationService(
            status: MigrationStatus(gate: .ready, mode: .importing)
        )
        let models = [makeModel(engine.service), makeModel(engine.service)]
        let observations = models.map { model in
            Task { await model.observe() }
        }
        for model in models {
            await observationSupport.wait { model.viewState.mode == .importing }
        }

        // When
        observations[1].cancel()
        await observations[1].value
        engine.update(gate: .ready, mode: .sharedPrimary)
        await observationSupport.wait { models[0].viewState.mode == .sharedPrimary }

        // Then
        #expect(models[1].viewState.mode == .importing)
        observations[0].cancel()
        await observations[0].value
    }

    /// 驗證重新檢查只送出一件工作；阻擋中送出帶著目前原因的重試，和阻擋畫面的重試是同一件工作
    ///
    /// - Parameter place: 狀態頁所在的畫面與預期送出的工作
    @Test("重新檢查只送出對應的工作", arguments: RecheckPlace.allCases)
    func recheck_各種畫面_只送出對應的工作(place: RecheckPlace) {
        // Given
        let engine = MockMigrationService()
        let model = makeModel(engine.service, viewState: place.viewState)

        // When
        model.recheck()

        // Then
        #expect(engine.requests == [place.expectedRequest])
        #expect(model.viewState == place.viewState)
    }

    // spectra-scenario: migration-diagnostics / Re-checking from the blocking screen
    /// 驗證匯入連續失敗三次而阻擋時，在狀態頁重新檢查只重試一次，失敗次數沒有先歸零
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test("阻擋中在狀態頁重新檢查只重試一次")
    func recheck_阻擋中_只重試一次() async throws {
        // Given
        let device = try MigrationTestDevice(
            inserting: [CategoryRecord(name: "Snacks"), CategoryRecord(name: "Snacks")]
        )
        for _ in 1...3 {
            let launch = await device.launch()
            try await launch.terminate()
        }
        let assembly = device.makeAssembly(
            at: MigrationTestValues().switchTime
        )
        let service = assembly.makeRuntime().service
        await service.finishPreparing()
        let viewState = makeViewState(from: await service.refreshStatus())
        let summaryCount = device.summaries.count
        let model = makeModel(service, viewState: viewState)

        // When
        model.recheck()
        await service.waitUntilIdle()
        let status = await service.refreshStatus()

        // Then
        #expect(viewState.blockReason == .switchNotCompleted(.repeatedFailures))
        #expect(device.summaries.count == summaryCount + 1)
        #expect(status.report?.ledger.status?.consecutiveImportFailures == 4)
        #expect(makeViewState(from: status).blockReason == .switchNotCompleted(.repeatedFailures))
        try await assembly.environment.close()
        try device.remove()
    }

    // spectra-scenario: migration-diagnostics / Tapping re-check repeatedly
    /// 驗證連按兩次重新檢查時不會有兩個匯入同時讀取資料，第一次完成切換之後也不再匯入
    ///
    /// - Throws: 建立裝置、關閉共用資料庫或刪除目錄失敗時丟出錯誤
    @Test("連按兩次重新檢查只匯入一次")
    func recheck_連按兩次_只匯入一次() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [OrderRecord.fixture()])
        let availableCapacity = LockedValue<Int64?>(0)
        let assembly = device.makeAssembly(readAvailableCapacity: { availableCapacity.value })
        let service = assembly.makeRuntime().service
        await service.finishPreparing()
        let viewState = makeViewState(from: await service.refreshStatus())
        let model = makeModel(service, viewState: viewState)
        availableCapacity.setValue(1_000_000_000)

        // When
        model.recheck()
        model.recheck()
        await service.waitUntilIdle()
        let status = await service.refreshStatus()

        // Then
        #expect(viewState.blockReason == .switchNotCompleted(.insufficientSpace))
        #expect(device.summaries.filter { $0.outcome == .completed }.count == 1)
        #expect(status.mode == .sharedPrimary)
        #expect(status.report?.ledger.status?.recordCounts[.order] == 1)
        try await assembly.environment.close()
        try device.remove()
    }
}

// MARK: - Nested Types

extension MigrationStatusModelTests {

    /// 按下重新檢查時狀態頁所在的畫面
    struct RecheckPlace: CustomTestStringConvertible, Sendable {

        /// 所有要驗證的畫面
        static let allCases: [RecheckPlace] = [
            Self(
                testDescription: "主內容裡的重新檢查",
                viewState: MigrationStatusViewState(mode: .needsAttention(.repeatedFailures)),
                expectedRequest: .refreshReport
            ),
            Self(
                testDescription: "阻擋中的重新檢查",
                viewState: MigrationStatusViewState(
                    mode: .needsAttention(.switchAborted),
                    blockReason: .switchNotCompleted(.switchAborted)
                ),
                expectedRequest: .resolveBlock(.retry, reason: .switchNotCompleted(.switchAborted))
            ),
        ]

        /// 顯示在測試結果裡的情境名稱
        let testDescription: String

        /// 按下時狀態頁顯示的值
        let viewState: MigrationStatusViewState

        /// 預期送出的工作
        let expectedRequest: MigrationRequest
    }
}

// MARK: - Private Method

private extension MigrationStatusModelTests {

    /// 建立使用指定操作的模型
    ///
    /// - Parameters:
    ///   - service: 遷移操作
    ///   - viewState: 一開始顯示的值
    /// - Returns: 還沒開始接收狀態的模型
    func makeModel(
        _ service: MigrationService,
        viewState: MigrationStatusViewState = MigrationStatusViewState()
    ) -> MigrationStatusModel {
        MigrationStatusModel(viewState: viewState, migrationService: service)
    }

    /// 依引擎的狀態組出狀態頁的內容
    ///
    /// - Parameter status: 引擎目前的狀態
    /// - Returns: 狀態頁的內容
    func makeViewState(from status: MigrationStatus) -> MigrationStatusViewState {
        var viewState = MigrationStatusViewState()
        viewState.receive(status)
        return viewState
    }
}
