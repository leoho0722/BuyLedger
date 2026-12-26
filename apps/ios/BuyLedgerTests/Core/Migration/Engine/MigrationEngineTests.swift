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

    // spectra-scenario: legacy-store-import / A second window prepares the shared database
    /// 驗證主內容已經可以出現時，第二個視窗要求準備不再執行，也不用等
    @Test
    func send_主內容出現後再要求準備_不再執行() async {
        // Given
        let probe = MigrationEngineProbe()
        let engine = probe.makeEngine(opensGateEarly: true)
        await probe.open()
        engine.send(.prepareLedger)
        await engine.waitUntilIdle()

        // When
        engine.send(.prepareLedger)
        await engine.waitUntilIdle()

        // Then
        let performed = await probe.performedRequests
        #expect(performed == [.prepareLedger])
        #expect(engine.status.gate == .ready)
    }

    /// 驗證準備還沒開放主內容時排入的第二次準備，輪到它時主內容已經出現就不執行
    @Test(.timeLimit(.minutes(1)))
    func send_排隊期間主內容出現_輪到時不執行() async {
        // Given
        let probe = MigrationEngineProbe()
        let engine = MigrationEngine { request, update in
            await probe.perform(request)
            update { $0.gate = .ready }
        }
        var starts = probe.starts.makeAsyncIterator()
        engine.send(.prepareLedger)
        _ = await starts.next()

        // When
        engine.send(.prepareLedger)
        engine.send(.importLegacyStore)
        await probe.open()
        await engine.waitUntilIdle()

        // Then
        let performed = await probe.performedRequests
        #expect(performed == [.prepareLedger, .importLegacyStore])
    }

    // spectra-scenario: shadow-dual-write / Two windows offer different actions
    /// 驗證一個視窗重試後阻擋原因改變時，另一個視窗依舊原因確認的動作不執行
    @Test(.timeLimit(.minutes(1)))
    func send_阻擋原因改變後依舊原因選擇動作_不執行() async {
        // Given
        let probe = MigrationEngineProbe()
        let firstReason = LaunchBlockReason.sharedUnavailable(.fileMissing)
        let secondReason = LaunchBlockReason.landingFailed(.notEqual, attemptCount: 2)
        let engine = MigrationEngine { request, update in
            let reason = request == .prepareLedger ? firstReason : secondReason
            update { $0.gate = .blocked(LaunchBlock(reason: reason)) }
            await probe.perform(request)
        }
        await probe.open()
        engine.send(.prepareLedger)
        await engine.waitUntilIdle()

        // When
        engine.send(.resolveBlock(.retry, reason: firstReason))
        engine.send(.resolveBlock(.continueWithLegacyStore, reason: firstReason))
        await engine.waitUntilIdle()

        // Then
        let performed = await probe.performedRequests
        #expect(performed == [.prepareLedger, .resolveBlock(.retry, reason: firstReason)])
        #expect(engine.status.gate == .blocked(LaunchBlock(reason: secondReason)))
    }

    // spectra-scenario: legacy-store-import / A comparison is requested while a blocking screen is shown
    /// 驗證阻擋畫面顯示時只讀出狀態頁的內容，匯入、比對、公式對照與重新檢查都不執行
    @Test("阻擋畫面顯示時只執行讀出內容的工作", .timeLimit(.minutes(1)))
    func send_阻擋畫面顯示時_只讀出內容() async {
        // Given
        let probe = MigrationEngineProbe()
        let gate = MigrationStatus.LaunchGate.blocked(
            LaunchBlock(reason: .switchAborted(.switchAborted))
        )
        let engine = MigrationEngine(initialGate: gate) { request, _ in
            await probe.perform(request)
        }
        await probe.open()
        let requests: [MigrationRequest] = [
            .compareStores, .compareStoresDaily, .checkFormulas, .importLegacyStore, .recheck,
            .refreshReport,
        ]

        // When
        for request in requests {
            engine.send(request)
        }
        await engine.waitUntilIdle()

        // Then
        let performed = await probe.performedRequests
        #expect(performed == [.refreshReport])
        #expect(engine.status.gate == gate)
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
