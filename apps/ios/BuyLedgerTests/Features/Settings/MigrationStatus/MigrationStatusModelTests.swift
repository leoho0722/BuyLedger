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

/// `MigrationStatusModel` 的單元測試，涵蓋接收引擎的狀態與每個按鈕送出的工作
///
/// - Note: 等待的狀態或工作一直沒有出現時不會停止等待，以時間上限讓測試失敗
@MainActor
@Suite(.timeLimit(.minutes(1)))
struct MigrationStatusModelTests {

    /// 驗證開始接收後要求重新讀出內容一次，並依序顯示引擎的每個狀態
    @Test("開始接收後要求內容一次並顯示每個狀態")
    func observe_引擎的狀態改變_要求內容並顯示每個狀態() async {
        // Given
        let engine = FakeMigrationService(status: MigrationStatus(gate: .ready))
        let model = makeModel(engine.service)
        let importing = MigrationStatusViewState(mode: .importing, receivedAt: Self.receivedTime)
        let imported = MigrationStatusViewState(mode: .imported, receivedAt: Self.receivedTime)

        // When
        let observation = Task { await model.observe() }
        engine.update(gate: .ready, mode: .importing)
        await ObservationTestSupport.wait { model.viewState == importing }
        engine.update(gate: .ready, mode: .imported)
        await ObservationTestSupport.wait { model.viewState == imported }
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
        let openedReason = LaunchBlockReason.switchAborted(.insufficientSpace)
        let laterReason = LaunchBlockReason.switchAborted(.repeatedFailures)
        let engine = FakeMigrationService(
            status: MigrationStatus(
                gate: .blocked(LaunchBlock(reason: openedReason)),
                mode: .needsAttention(.insufficientSpace)
            )
        )
        let model = makeModel(
            engine.service,
            viewState: MigrationStatusViewState(openedFrom: openedReason)
        )

        // When
        let initialReason = model.viewState.blockReason
        let observation = Task { await model.observe() }
        await ObservationTestSupport.wait { model.viewState.receivedAt != nil }
        let receivedReason = model.viewState.blockReason
        engine.update(
            gate: .blocked(LaunchBlock(reason: laterReason)),
            mode: .needsAttention(.repeatedFailures)
        )
        await ObservationTestSupport.wait { model.viewState.blockReason == laterReason }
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
        let engine = FakeMigrationService(
            status: MigrationStatus(gate: .ready, mode: .importing)
        )
        let models = [makeModel(engine.service), makeModel(engine.service)]
        let observations = models.map { model in
            Task { await model.observe() }
        }
        for model in models {
            await ObservationTestSupport.wait { model.viewState.mode == .importing }
        }

        // When
        observations[1].cancel()
        await observations[1].value
        engine.update(gate: .ready, mode: .imported)
        await ObservationTestSupport.wait { models[0].viewState.mode == .imported }

        // Then
        #expect(models[1].viewState.mode == .importing)
        observations[0].cancel()
        await observations[0].value
    }

    /// 驗證每個按鈕只送出對應的一件工作；阻擋中重新檢查時送出帶著目前原因的重試，
    /// 和阻擋畫面的重試是同一件工作
    ///
    /// - Parameter operation: 按下的按鈕與預期送出的工作
    @Test("每個按鈕只送出對應的工作", arguments: Operation.allCases)
    func 按鈕_按下_只送出對應的工作(operation: Operation) {
        // Given
        let engine = FakeMigrationService()
        let model = makeModel(engine.service, viewState: operation.viewState)

        // When
        operation.perform(on: model)

        // Then
        #expect(engine.requests == [operation.expectedRequest])
        #expect(model.viewState == operation.viewState)
    }

    // spectra-scenario: migration-diagnostics / Re-checking from the blocking screen
    /// 驗證匯入連續失敗三次而阻擋時，在狀態頁重新檢查只重試一次，失敗次數沒有先歸零，也不能比對
    ///
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test("阻擋中在狀態頁重新檢查只重試一次")
    func recheck_阻擋中_只重試一次() async throws {
        // Given
        let device = try MigrationTestDevice(
            inserting: [CategoryRecord(name: "Snacks"), CategoryRecord(name: "Snacks")]
        )
        for _ in 1...3 {
            let launch = await device.launchSharedBuild()
            try await launch.terminate()
        }
        let assembly = device.makeAssembly(
            at: MigrationTestDevice.switchTime,
            buildPrimaryStore: .shared
        )
        let service = assembly.makeRuntime().service
        await service.finishPreparing()
        let viewState = makeViewState(from: await service.refreshedStatus())
        let summaryCount = device.summaries.count
        let model = makeModel(service, viewState: viewState)

        // When
        model.recheck()
        await service.waitUntilIdle()
        let status = await service.refreshedStatus()

        // Then
        #expect(viewState.blockReason == .switchAborted(.repeatedFailures))
        #expect(!viewState.isCheckAvailable)
        #expect(device.summaries.count == summaryCount + 1)
        #expect(status.report?.ledger.status?.consecutiveImportFailures == 4)
        #expect(makeViewState(from: status).blockReason == .switchAborted(.repeatedFailures))
        try await assembly.environment.close()
        try device.remove()
    }

    // spectra-scenario: migration-diagnostics / Re-checking after three failures
    /// 驗證連續失敗三次後重新檢查，會再匯入一次，失敗次數從零重新計算
    ///
    /// - Throws: 建立裝置、關閉共用資料庫或刪除目錄失敗時丟出錯誤
    @Test("連續失敗三次後重新檢查會再匯入，失敗次數重新計算")
    func recheck_連續失敗三次之後_失敗次數歸零並再匯入() async throws {
        // Given
        let device = try MigrationTestDevice(
            inserting: [CategoryRecord(name: "Snacks"), CategoryRecord(name: "Snacks")]
        )
        for _ in 1...3 {
            let assembly = device.makeAssembly()
            let service = assembly.makeRuntime().service
            await service.finishPreparing()
            service.send(.importLegacyStore)
            await service.waitUntilIdle()
            try await assembly.environment.close()
        }
        let assembly = device.makeAssembly()
        let service = assembly.makeRuntime().service
        await service.finishPreparing()
        let statusBeforeRecheck = await service.refreshedStatus().report?.ledger.status
        let model = makeModel(service)

        // When
        model.recheck()
        await service.waitUntilIdle()
        let status = await service.currentStatus().report?.ledger.status

        // Then
        #expect(statusBeforeRecheck?.consecutiveImportFailures == 3)
        #expect(status?.consecutiveImportFailures == 1)
        #expect(device.summaries.count == 4)
        try await assembly.environment.close()
        try device.remove()
    }

    // spectra-scenario: migration-diagnostics / Tapping re-check repeatedly
    /// 驗證連按兩次重新檢查時，匯入依序執行，不會有兩個匯入同時讀取資料，也不會重複匯入
    ///
    /// - Throws: 建立裝置、關閉共用資料庫或刪除目錄失敗時丟出錯誤
    @Test("連按兩次重新檢查只匯入一次")
    func recheck_連按兩次_只匯入一次() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        let assembly = device.makeAssembly()
        let service = assembly.makeRuntime().service
        await service.finishPreparing()
        let model = makeModel(service)

        // When
        model.recheck()
        model.recheck()
        await service.waitUntilIdle()

        // Then
        #expect(device.summaries.map(\.outcome) == [.completed])
        #expect(
            await service.currentStatus().report?.ledger.status?.recordCounts[.order] == 1
        )
        try await assembly.environment.close()
        try device.remove()
    }

    // spectra-scenario: migration-diagnostics / Running a comparison on demand
    /// 驗證立即比對會比對一次，結束時更新最後比對的時間與結果，也對照一次公式
    ///
    /// - Throws: 建立裝置、關閉共用資料庫或刪除目錄失敗時丟出錯誤
    @Test("立即比對後更新最後比對的時間與結果")
    func compareStores_匯入完成之後_更新最後比對的時間與結果() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        try await device.launchAfterImport().terminate()
        let assembly = device.makeAssembly()
        let service = assembly.makeRuntime().service
        await service.finishPreparing()
        let model = makeModel(service)

        // When
        model.compareStores()
        await service.waitUntilIdle()

        // Then
        let status = try #require(await service.currentStatus().report?.ledger.status)
        #expect(status.shadow.checkCount == 1)
        #expect(status.shadow.lastCheckAt == EpochMilliseconds(MigrationTestDevice.launchTime))
        #expect(status.shadow.lastCheckOutcome == .matched)
        #expect(status.formula.checkCount == 1)
        try await assembly.environment.close()
        try device.remove()
    }

    // spectra-scenario: migration-diagnostics / Tapping compare-now during a comparison
    /// 驗證比對途中連按兩次立即比對，結束後只再比對一次
    @Test("比對途中連按兩次立即比對只再比對一次")
    func compareStores_比對途中連按兩次_只再比對一次() async {
        // Given
        let probe = MigrationEngineProbe()
        let engine = probe.makeEngine()
        var starts = probe.starts.makeAsyncIterator()
        engine.send(.compareStores)
        _ = await starts.next()
        let model = makeModel(
            MigrationService(
                prepare: { AsyncStream { $0.finish() } },
                send: { engine.send($0) },
                statuses: { AsyncStream { $0.finish() } },
                waitUntilIdle: { await engine.waitUntilIdle() }
            )
        )

        // When
        model.compareStores()
        model.compareStores()
        await probe.open()
        await engine.waitUntilIdle()

        // Then
        let performedRequests = await probe.performedRequests
        #expect(performedRequests == [.compareStores, .compareStores])
    }

    /// 驗證立即對照只對照公式，不比對資料庫
    ///
    /// - Throws: 建立裝置、關閉共用資料庫或刪除目錄失敗時丟出錯誤
    @Test("立即對照只對照公式")
    func checkFormulas_匯入完成之後_只對照公式() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        try await device.launchAfterImport().terminate()
        let assembly = device.makeAssembly()
        let service = assembly.makeRuntime().service
        await service.finishPreparing()
        let model = makeModel(service)

        // When
        model.checkFormulas()
        await service.waitUntilIdle()

        // Then
        let status = try #require(await service.currentStatus().report?.ledger.status)
        #expect(status.formula.checkCount == 1)
        #expect(status.shadow.checkCount == 0)
        try await assembly.environment.close()
        try device.remove()
    }
}

// MARK: - Nested Types

extension MigrationStatusModelTests {

    /// 狀態頁的一個按鈕
    enum Operation: CaseIterable, Sendable {

        /// 主內容裡的重新檢查
        case recheck

        /// 阻擋中的重新檢查
        case recheckWhileBlocked

        /// 立即比對
        case compareStores

        /// 立即對照公式
        case checkFormulas

        /// 按下時狀態頁顯示的值
        var viewState: MigrationStatusViewState {
            switch self {
            case .recheck:
                MigrationStatusViewState(mode: .needsAttention(.repeatedFailures))

            case .recheckWhileBlocked:
                MigrationStatusViewState(
                    mode: .needsAttention(.switchAborted),
                    blockReason: .switchAborted(.switchAborted)
                )

            case .compareStores, .checkFormulas:
                MigrationStatusViewState(mode: .imported)
            }
        }

        /// 預期送出的工作
        var expectedRequest: MigrationRequest {
            switch self {
            case .recheck:
                .recheck

            case .recheckWhileBlocked:
                .resolveBlock(.retry, reason: .switchAborted(.switchAborted))

            case .compareStores:
                .compareStores

            case .checkFormulas:
                .checkFormulas
            }
        }

        /// 按下按鈕
        ///
        /// - Parameter model: 狀態頁的模型
        @MainActor
        func perform(on model: MigrationStatusModel) {
            switch self {
            case .recheck, .recheckWhileBlocked:
                model.recheck()

            case .compareStores:
                model.compareStores()

            case .checkFormulas:
                model.checkFormulas()
            }
        }
    }
}

// MARK: - Private Method

private extension MigrationStatusModelTests {

    /// 收到狀態的固定時間
    static let receivedTime = MigrationTestDevice.launchTime

    /// 建立時間固定的模型
    ///
    /// - Parameters:
    ///   - service: 遷移操作
    ///   - viewState: 一開始顯示的值
    /// - Returns: 還沒開始接收狀態的模型
    func makeModel(
        _ service: MigrationService,
        viewState: MigrationStatusViewState = MigrationStatusViewState()
    ) -> MigrationStatusModel {
        MigrationStatusModel(
            viewState: viewState,
            migrationService: service,
            now: { MigrationTestDevice.launchTime }
        )
    }

    /// 依引擎的狀態組出狀態頁的內容
    ///
    /// - Parameter status: 引擎目前的狀態
    /// - Returns: 狀態頁的內容
    func makeViewState(from status: MigrationStatus) -> MigrationStatusViewState {
        var viewState = MigrationStatusViewState()
        viewState.receive(status, at: Self.receivedTime)
        return viewState
    }
}
