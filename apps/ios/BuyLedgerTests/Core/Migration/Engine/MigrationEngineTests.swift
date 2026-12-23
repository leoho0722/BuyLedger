//
//  MigrationEngineTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/23.
//

import Testing

@testable import BuyLedger

/// `MigrationEngine` 排隊與執行順序的單元測試
struct MigrationEngineTests {

    // spectra-scenario: legacy-store-import / Re-check during an import
    /// 驗證匯入中送兩次重新檢查時，匯入結束後只重新檢查一次
    @Test
    func send_匯入中送兩次重新檢查_之後只執行一次() async {
        // Given
        let probe = MigrationEngineProbe()
        let engine = probe.makeEngine()
        var starts = probe.starts.makeAsyncIterator()
        engine.send(.importLegacyStore)
        _ = await starts.next()

        // When
        engine.send(.recheck)
        engine.send(.recheck)
        await probe.open()
        await engine.waitUntilIdle()

        // Then
        let performed = await probe.performedRequests
        #expect(performed == [.importLegacyStore, .recheck])
    }

    // spectra-scenario: legacy-store-import / Requests run in the order they were sent
    /// 驗證不同種類的工作依送入順序執行
    @Test
    func send_依序送入不同工作_依送入順序執行() async {
        // Given
        let probe = MigrationEngineProbe()
        let engine = probe.makeEngine()

        // When
        engine.send(.recheck)
        engine.send(.importLegacyStore)
        await probe.open()
        await engine.waitUntilIdle()

        // Then
        let performed = await probe.performedRequests
        #expect(performed == [.recheck, .importLegacyStore])
    }

    /// 驗證前一件工作還沒結束時不開始下一件
    @Test
    func send_前一件執行中_同一時間只執行一件() async {
        // Given
        let probe = MigrationEngineProbe()
        let engine = probe.makeEngine()
        var starts = probe.starts.makeAsyncIterator()
        engine.send(.importLegacyStore)
        _ = await starts.next()

        // When
        engine.send(.recheck)
        await probe.open()
        await engine.waitUntilIdle()

        // Then
        let maximumRunningCount = await probe.maximumRunningCount
        #expect(maximumRunningCount == 1)
    }

    /// 驗證正在執行的工作不算在佇列內，再送一次會排入下一次
    @Test
    func send_同一種工作執行中_排入下一次() async {
        // Given
        let probe = MigrationEngineProbe()
        let engine = probe.makeEngine()
        var starts = probe.starts.makeAsyncIterator()
        engine.send(.recheck)
        _ = await starts.next()

        // When
        engine.send(.recheck)
        await probe.open()
        await engine.waitUntilIdle()

        // Then
        let performed = await probe.performedRequests
        #expect(performed == [.recheck, .recheck])
    }

    // spectra-scenario: legacy-store-import / A second window requests the import
    /// 驗證同一次啟動重複要求匯入時只匯入一次，重新檢查不受限
    @Test
    func send_匯入結束後再要求匯入_不再執行() async {
        // Given
        let probe = MigrationEngineProbe()
        let engine = probe.makeEngine()
        await probe.open()
        engine.send(.importLegacyStore)
        await engine.waitUntilIdle()

        // When
        engine.send(.importLegacyStore)
        engine.send(.recheck)
        await engine.waitUntilIdle()

        // Then
        let performed = await probe.performedRequests
        #expect(performed == [.importLegacyStore, .recheck])
    }

    /// 驗證佇列清空後再送入的工作仍會執行
    @Test
    func send_佇列清空之後_繼續執行新的工作() async {
        // Given
        let probe = MigrationEngineProbe()
        let engine = probe.makeEngine()
        await probe.open()
        engine.send(.importLegacyStore)
        await engine.waitUntilIdle()

        // When
        engine.send(.recheck)
        await engine.waitUntilIdle()

        // Then
        let performed = await probe.performedRequests
        #expect(performed == [.importLegacyStore, .recheck])
    }

    /// 驗證沒有任何工作時不會停住
    @Test
    func waitUntilIdle_沒有工作_直接返回() async {
        // Given
        let probe = MigrationEngineProbe()
        let engine = probe.makeEngine()

        // When
        await engine.waitUntilIdle()

        // Then
        let performed = await probe.performedRequests
        #expect(performed.isEmpty)
    }
}
