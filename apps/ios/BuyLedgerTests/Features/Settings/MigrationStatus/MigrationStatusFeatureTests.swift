//
//  MigrationStatusFeatureTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/24.
//

import BuyLedgerShared
import ComposableArchitecture
import Foundation
import Testing

@testable import BuyLedger

/// `MigrationStatusFeature` 的單元測試，涵蓋四種模式的呈現內容與重新檢查
@MainActor
struct MigrationStatusFeatureTests {

    // MARK: - Tests

    /// 驗證收到還沒匯入、匯入完成或需要處理時，更新模式並讀出最新的內容
    ///
    /// - Parameter mode: 引擎回報的模式
    @Test(
        arguments: [
            .notImported,
            .imported,
            .needsAttention(.insufficientSpace),
        ] as [MigrationMode]
    )
    func modeReceived_不在匯入中_更新模式並讀出內容(mode: MigrationMode) async {
        // Given
        let report = MigrationReport(legacyRecordCounts: [.order: 120], ledger: nil)
        let store = TestStore(initialState: MigrationStatusFeature.State()) {
            MigrationStatusFeature()
        } withDependencies: {
            $0.migrationService.report = { report }
        }

        // When
        await store.send(.modeReceived(mode)) {
            $0.mode = mode
        }

        // Then
        await store.receive(\.reportResponse) {
            $0.report = report
        }
    }

    /// 驗證畫面出現後依序收到每個模式，匯入期間保留原本的內容，結束後才重讀
    @Test
    func task_引擎從匯入中變成完成_結束後才重讀內容() async {
        // Given
        let (modes, continuation) = AsyncStream.makeStream(of: MigrationMode.self)
        let reports = LockIsolated([
            MigrationReport(legacyRecordCounts: [.order: 120], ledger: nil),
            MigrationReport(legacyRecordCounts: [.order: 121], ledger: nil),
        ])
        let store = TestStore(initialState: MigrationStatusFeature.State()) {
            MigrationStatusFeature()
        } withDependencies: {
            $0.migrationService.modes = { modes }
            $0.migrationService.report = {
                reports.withValue {
                    $0.removeFirst()
                }
            }
        }

        // When
        await store.send(.view(.task))

        // Then
        continuation.yield(.notImported)
        await store.receive(\.modeReceived) {
            $0.mode = .notImported
        }
        await store.receive(\.reportResponse) {
            $0.report = MigrationReport(legacyRecordCounts: [.order: 120], ledger: nil)
        }
        continuation.yield(.importing)
        await store.receive(\.modeReceived) {
            $0.mode = .importing
        }
        #expect(reports.value.count == 1)
        continuation.yield(.imported)
        await store.receive(\.modeReceived) {
            $0.mode = .imported
        }
        await store.receive(\.reportResponse) {
            $0.report = MigrationReport(legacyRecordCounts: [.order: 121], ledger: nil)
        }
        continuation.finish()
        await store.finish()
    }

    // spectra-scenario: migration-diagnostics / Re-checking after three failures
    /// 驗證連續失敗三次後按下重新檢查，會再匯入一次，失敗次數從零重新計算
    ///
    /// - Throws: 建立裝置、關閉共用資料庫或刪除目錄失敗時丟出錯誤
    @Test(.timeLimit(.minutes(1)))
    func recheckButtonTapped_連續失敗三次之後_失敗次數歸零並再匯入() async throws {
        // Given
        let device = try MigrationTestDevice(
            inserting: [CategoryRecord(name: "Snacks"), CategoryRecord(name: "Snacks")]
        )
        let assembly = device.makeAssembly()
        let service = assembly.makeService()
        for _ in 1...4 {
            service.send(.importLegacyStore)
            await service.prepare()
        }
        let failuresBeforeRecheck = await service.report().ledger?.consecutiveImportFailures
        let store = makeStore(service: service)

        // When
        await store.send(.view(.recheckButtonTapped))

        // Then
        await store.finish()
        await service.prepare()
        #expect(failuresBeforeRecheck == 3)
        #expect(await service.report().ledger?.consecutiveImportFailures == 1)
        #expect(device.summaries.count == 4)
        try await assembly.environment.close()
        try device.remove()
    }

    // spectra-scenario: migration-diagnostics / Tapping re-check repeatedly
    /// 驗證連按兩次重新檢查時，匯入依序執行，不會有兩個匯入同時讀取資料，也不會重複匯入
    ///
    /// - Throws: 建立裝置、關閉共用資料庫或刪除目錄失敗時丟出錯誤
    @Test(.timeLimit(.minutes(1)))
    func recheckButtonTapped_連按兩次_只匯入一次() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        let assembly = device.makeAssembly()
        let service = assembly.makeService()
        await service.prepare()
        let store = makeStore(service: service)

        // When
        await store.send(.view(.recheckButtonTapped))
        await store.send(.view(.recheckButtonTapped))

        // Then
        await store.finish()
        await service.prepare()
        #expect(device.summaries.map(\.outcome) == [.completed])
        #expect(await service.report().ledger?.recordCounts[.order] == 1)
        try await assembly.environment.close()
        try device.remove()
    }
}

// MARK: - Private Method

private extension MigrationStatusFeatureTests {

    /// 建立使用指定遷移服務的狀態頁 store
    ///
    /// - Parameter service: 遷移服務
    /// - Returns: 狀態頁的 `TestStore`
    func makeStore(service: MigrationService) -> TestStoreOf<MigrationStatusFeature> {
        TestStore(initialState: MigrationStatusFeature.State()) {
            MigrationStatusFeature()
        } withDependencies: {
            $0.migrationService = service
        }
    }
}
