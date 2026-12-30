//
//  MigrationEngineStatusTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/23.
//

import Testing

@testable import BuyLedger

/// `MigrationEngine` 目前狀態、狀態串流與關卡串流的單元測試
struct MigrationEngineStatusTests {

    /// 驗證工作執行中更新的狀態立即反映
    @Test
    func status_工作執行中更新_立即反映() async {
        // Given
        let probe = MigrationEngineProbe()
        let engine = probe.makeEngine(reporting: .importing)
        var starts = probe.starts.makeAsyncIterator()

        // When
        engine.send(.cleanUpAfterLaunch)
        _ = await starts.next()

        // Then
        #expect(engine.status == MigrationStatus(gate: .checking, mode: .importing))
        #expect(!engine.isIdle)
        await probe.releaseRequests()
        await engine.waitUntilIdle()
    }

    /// 驗證工作結束後保留最後一次更新的狀態
    @Test
    func status_工作完成_是最後一次更新的狀態() async {
        // Given
        let probe = MigrationEngineProbe()
        let engine = probe.makeEngine(reporting: .importing, finalMode: .sharedPrimary)
        await probe.releaseRequests()

        // When
        engine.send(.cleanUpAfterLaunch)
        await engine.waitUntilIdle()

        // Then
        #expect(engine.status.mode == .sharedPrimary)
        #expect(engine.isIdle)
    }

    /// 驗證每位訂閱者先收到目前的狀態，再依序收到每次改變
    @Test
    func statuses_兩位訂閱者_各自依序收到每次改變() async {
        // Given
        let probe = MigrationEngineProbe()
        let engine = probe.makeEngine(reporting: .importing, finalMode: .sharedPrimary)
        await probe.releaseRequests()
        let first = engine.statuses()
        let second = engine.statuses()

        // When
        engine.send(.cleanUpAfterLaunch)
        await engine.waitUntilIdle()

        // Then
        let firstModes = await collectModes(from: first, count: 3)
        let secondModes = await collectModes(from: second, count: 3)
        #expect(firstModes == [.notImported, .importing, .sharedPrimary])
        #expect(secondModes == [.notImported, .importing, .sharedPrimary])
    }

    /// 驗證更新後的狀態與目前相同時不重複送出
    @Test
    func statuses_狀態沒有改變_不重複送出() async {
        // Given
        let probe = MigrationEngineProbe()
        let engine = probe.makeEngine(reporting: .notImported, finalMode: .sharedPrimary)
        await probe.releaseRequests()
        let stream = engine.statuses()

        // When
        engine.send(.cleanUpAfterLaunch)
        await engine.waitUntilIdle()

        // Then
        let modes = await collectModes(from: stream, count: 2)
        #expect(modes == [.notImported, .sharedPrimary])
    }

    /// 驗證工作執行中才訂閱時，先收到當下的狀態
    @Test
    func statuses_工作執行中訂閱_先收到當下的狀態() async {
        // Given
        let probe = MigrationEngineProbe()
        let engine = probe.makeEngine(reporting: .importing, finalMode: .notImported)
        var starts = probe.starts.makeAsyncIterator()
        engine.send(.cleanUpAfterLaunch)
        _ = await starts.next()

        // When
        let stream = engine.statuses()
        await probe.releaseRequests()
        await engine.waitUntilIdle()

        // Then
        let modes = await collectModes(from: stream, count: 2)
        #expect(modes == [.importing, .notImported])
    }

    /// 驗證主內容可以出現時關卡的串流就結束，不等正在執行的工作結束
    @Test(.timeLimit(.hangLimit))
    func launchGates_工作還在執行_主內容可以出現就結束() async {
        // Given
        let probe = MigrationEngineProbe()
        let engine = probe.makeEngine(opensGateEarly: true)

        // When
        let stream = engine.launchGates()
        engine.send(.prepareLedger)
        let gates = await collectGates(from: stream)

        // Then
        #expect(gates == [.checking, .ready])
        #expect(!engine.isIdle)
        await probe.releaseRequests()
        await engine.waitUntilIdle()
    }

    /// 驗證主內容已經可以出現時，關卡的串流只送出一次就結束
    @Test(.timeLimit(.hangLimit))
    func launchGates_主內容已經可以出現_送出後立刻結束() async {
        // Given
        let probe = MigrationEngineProbe()
        let engine = probe.makeEngine(opensGateEarly: true)
        await probe.releaseRequests()
        engine.send(.prepareLedger)
        await engine.waitUntilIdle()

        // When
        let gates = await collectGates(from: engine.launchGates())

        // Then
        #expect(gates == [.ready])
    }

    /// 驗證要先復原 SwiftData 時關卡的串流就結束，因為這次啟動不會再放行
    @Test(.timeLimit(.hangLimit))
    func launchGates_要先復原SwiftData_送出後結束() async {
        // Given
        let engine = MigrationEngine { _, update in
            update { $0.gate = .legacyStoreUnavailable }
        }
        let stream = engine.launchGates()

        // When
        engine.send(.prepareLedger)
        let gates = await collectGates(from: stream)

        // Then
        #expect(gates == [.checking, .legacyStoreUnavailable])
    }

    /// 驗證阻擋時關卡的串流不結束，使用者選的動作做完後接著收到新的關卡
    @Test(.timeLimit(.hangLimit))
    func launchGates_先阻擋再放行_收到每次改變() async {
        // Given
        let block = LaunchBlock(reason: .stateFileUnwritable)
        let engine = MigrationEngine { request, update in
            update { $0.gate = request == .prepareLedger ? .blocked(block) : .preparing }
            if request != .prepareLedger {
                update { status in
                    status.mode = .sharedPrimary
                    status.gate = .ready
                }
            }
        }
        let stream = engine.launchGates()

        // When
        engine.send(.prepareLedger)
        await engine.waitUntilIdle()
        engine.send(.resolveBlock(.retry, reason: block.reason))
        let gates = await collectGates(from: stream)

        // Then
        #expect(gates == [.checking, .blocked(block), .preparing, .ready])
    }
}

// MARK: - Private Method

private extension MigrationEngineStatusTests {

    /// 收集關卡串流的全部內容
    ///
    /// - Parameter stream: 關卡的串流
    /// - Returns: 依收到順序排列的關卡
    func collectGates(
        from stream: AsyncStream<MigrationStatus.LaunchGate>
    ) async -> [MigrationStatus.LaunchGate] {
        var gates: [MigrationStatus.LaunchGate] = []
        for await gate in stream {
            gates.append(gate)
        }
        return gates
    }

    /// 從串流收集指定個數的模式
    ///
    /// - Parameters:
    ///   - stream: 狀態串流
    ///   - count: 要收集的個數
    /// - Returns: 依收到順序排列的模式
    func collectModes(
        from stream: AsyncStream<MigrationStatus>,
        count: Int
    ) async -> [MigrationMode] {
        var modes: [MigrationMode] = []
        for await status in stream.prefix(count) {
            modes.append(status.mode)
        }
        return modes
    }
}
