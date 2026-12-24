//
//  MigrationEngineStatusTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/23.
//

import Testing

@testable import BuyLedger

/// `MigrationEngine` 目前狀態、狀態串流與等待主內容出現的單元測試
struct MigrationEngineStatusTests {

    /// 驗證工作執行中更新的狀態立即反映
    @Test
    func status_工作執行中更新_立即反映() async {
        // Given
        let probe = MigrationEngineProbe()
        let engine = probe.makeEngine(reporting: .importing)
        var starts = probe.starts.makeAsyncIterator()

        // When
        engine.send(.importLegacyStore)
        _ = await starts.next()

        // Then
        #expect(engine.status == MigrationStatus(gate: .preparing, mode: .importing))
        #expect(!engine.isIdle)
        await probe.open()
        await engine.waitUntilIdle()
    }

    /// 驗證工作結束後保留最後一次更新的狀態
    @Test
    func status_工作完成_是最後一次更新的狀態() async {
        // Given
        let probe = MigrationEngineProbe()
        let engine = probe.makeEngine(reporting: .importing, finalMode: .imported)
        await probe.open()

        // When
        engine.send(.importLegacyStore)
        await engine.waitUntilIdle()

        // Then
        #expect(engine.status.mode == .imported)
        #expect(engine.isIdle)
    }

    /// 驗證每位訂閱者先收到目前的狀態，再依序收到每次改變
    @Test
    func statuses_兩位訂閱者_各自依序收到每次改變() async {
        // Given
        let probe = MigrationEngineProbe()
        let engine = probe.makeEngine(reporting: .importing, finalMode: .imported)
        await probe.open()
        let first = engine.statuses()
        let second = engine.statuses()

        // When
        engine.send(.importLegacyStore)
        await engine.waitUntilIdle()

        // Then
        let firstModes = await collectModes(from: first, count: 3)
        let secondModes = await collectModes(from: second, count: 3)
        #expect(firstModes == [.notImported, .importing, .imported])
        #expect(secondModes == [.notImported, .importing, .imported])
    }

    /// 驗證更新後的狀態與目前相同時不重複送出
    @Test
    func statuses_狀態沒有改變_不重複送出() async {
        // Given
        let probe = MigrationEngineProbe()
        let engine = probe.makeEngine(reporting: .notImported, finalMode: .imported)
        await probe.open()
        let stream = engine.statuses()

        // When
        engine.send(.importLegacyStore)
        await engine.waitUntilIdle()

        // Then
        let modes = await collectModes(from: stream, count: 2)
        #expect(modes == [.notImported, .imported])
    }

    /// 驗證工作執行中才訂閱時，先收到當下的狀態
    @Test
    func statuses_工作執行中訂閱_先收到當下的狀態() async {
        // Given
        let probe = MigrationEngineProbe()
        let engine = probe.makeEngine(reporting: .importing, finalMode: .notImported)
        var starts = probe.starts.makeAsyncIterator()
        engine.send(.importLegacyStore)
        _ = await starts.next()

        // When
        let stream = engine.statuses()
        await probe.open()
        await engine.waitUntilIdle()

        // Then
        let modes = await collectModes(from: stream, count: 2)
        #expect(modes == [.importing, .notImported])
    }

    // spectra-scenario: shadow-dual-write / The app is closed after every use
    /// 驗證主內容可以出現時就返回，不等正在執行的工作結束
    @Test(.timeLimit(.minutes(1)))
    func waitForGate_工作還在執行_主內容可以出現就返回() async {
        // Given
        let probe = MigrationEngineProbe()
        let engine = probe.makeEngine(opensGateEarly: true)

        // When
        engine.send(.prepareLedger)
        await engine.waitForGate()

        // Then
        #expect(engine.status.gate == .ready)
        #expect(!engine.isIdle)
        await probe.open()
        await engine.waitUntilIdle()
    }

    /// 驗證主內容已經可以出現時，等待立刻返回
    @Test(.timeLimit(.minutes(1)))
    func waitForGate_主內容已經可以出現_立刻返回() async {
        // Given
        let probe = MigrationEngineProbe()
        let engine = probe.makeEngine(opensGateEarly: true)
        await probe.open()
        engine.send(.prepareLedger)
        await engine.waitUntilIdle()

        // When
        await engine.waitForGate()

        // Then
        #expect(engine.status.gate == .ready)
    }
}

// MARK: - Private Method

private extension MigrationEngineStatusTests {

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
