//
//  MigrationEngineModeStreamTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/23.
//

import Testing

@testable import BuyLedger

/// `MigrationEngine` 目前模式與模式串流的單元測試
struct MigrationEngineModeStreamTests {

    /// 驗證工作執行中回報的模式立即反映
    @Test
    func mode_工作執行中回報模式_立即反映() async {
        // Given
        let probe = MigrationEngineProbe()
        let engine = probe.makeEngine(reporting: .importing)
        var starts = probe.starts.makeAsyncIterator()

        // When
        engine.send(.importLegacyStore)
        _ = await starts.next()

        // Then
        #expect(engine.mode == .importing)
        await probe.open()
        await engine.waitUntilIdle()
    }

    /// 驗證工作結束後的模式是執行結果
    @Test
    func mode_工作完成_是回傳的模式() async {
        // Given
        let probe = MigrationEngineProbe()
        let engine = probe.makeEngine(reporting: .importing, finalMode: .imported)
        await probe.open()

        // When
        engine.send(.importLegacyStore)
        await engine.waitUntilIdle()

        // Then
        #expect(engine.mode == .imported)
    }

    /// 驗證每位訂閱者先收到目前的模式，再依序收到每次改變
    @Test
    func modes_兩位訂閱者_各自依序收到每次改變() async {
        // Given
        let probe = MigrationEngineProbe()
        let engine = probe.makeEngine(reporting: .importing, finalMode: .imported)
        await probe.open()
        let first = engine.modes()
        let second = engine.modes()

        // When
        engine.send(.importLegacyStore)
        await engine.waitUntilIdle()

        // Then
        let firstModes = await Self.collect(first, count: 3)
        let secondModes = await Self.collect(second, count: 3)
        #expect(firstModes == [.notImported, .importing, .imported])
        #expect(secondModes == [.notImported, .importing, .imported])
    }

    /// 驗證回報的模式與目前相同時不重複送出
    @Test
    func modes_模式沒有改變_不重複送出() async {
        // Given
        let probe = MigrationEngineProbe()
        let engine = probe.makeEngine(reporting: .notImported, finalMode: .imported)
        await probe.open()
        let stream = engine.modes()

        // When
        engine.send(.importLegacyStore)
        await engine.waitUntilIdle()

        // Then
        let modes = await Self.collect(stream, count: 2)
        #expect(modes == [.notImported, .imported])
    }

    /// 驗證工作執行中才訂閱時，先收到當下的模式
    @Test
    func modes_工作執行中訂閱_先收到當下的模式() async {
        // Given
        let probe = MigrationEngineProbe()
        let engine = probe.makeEngine(reporting: .importing)
        var starts = probe.starts.makeAsyncIterator()
        engine.send(.importLegacyStore)
        _ = await starts.next()

        // When
        let stream = engine.modes()
        await probe.open()
        await engine.waitUntilIdle()

        // Then
        let modes = await Self.collect(stream, count: 2)
        #expect(modes == [.importing, .notImported])
    }
}

// MARK: - Private Method

private extension MigrationEngineModeStreamTests {

    /// 從串流收集指定個數的模式
    ///
    /// - Parameters:
    ///   - stream: 模式串流
    ///   - count: 要收集的個數
    /// - Returns: 依收到順序排列的模式
    static func collect(
        _ stream: AsyncStream<MigrationMode>,
        count: Int
    ) async -> [MigrationMode] {
        var modes: [MigrationMode] = []
        for await mode in stream.prefix(count) {
            modes.append(mode)
        }
        return modes
    }
}
