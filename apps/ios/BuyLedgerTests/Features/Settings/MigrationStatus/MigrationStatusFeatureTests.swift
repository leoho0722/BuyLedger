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

    // MARK: - Properties

    /// 一筆匯入記錄的問題
    nonisolated private static let issue = MigrationIssue(
        code: "duplicateOrderID",
        entity: "order",
        reference: "A0001",
        detail: ""
    )

    /// 各種模式與共用資料庫紀錄的組合
    nonisolated private static let contentCases: [ContentCase] = [
        ContentCase(mode: .notImported, ledger: .missing, orderCount: nil, issuesContent: .empty),
        ContentCase(
            mode: .notImported,
            ledger: .unreadable,
            orderCount: .init(entity: .order, legacyCount: 121, sharedCount: nil),
            issuesContent: .unavailable
        ),
        ContentCase(
            mode: .needsAttention(.insufficientSpace),
            ledger: .missing,
            orderCount: nil,
            issuesContent: .empty
        ),
        ContentCase(
            mode: .notImported,
            ledger: makeLedger(isImportCompleted: false, issues: [issue]),
            orderCount: nil,
            issuesContent: .items([issue])
        ),
        ContentCase(
            mode: .imported,
            ledger: makeLedger(isImportCompleted: true),
            orderCount: .init(entity: .order, legacyCount: 121, sharedCount: 120),
            issuesContent: .empty
        ),
        ContentCase(
            mode: .needsAttention(.repeatedFailures),
            ledger: makeLedger(isImportCompleted: false, issues: [issue]),
            orderCount: .init(entity: .order, legacyCount: 121, sharedCount: nil),
            issuesContent: .items([issue])
        ),
        ContentCase(
            mode: .needsAttention(.sharedDatabaseUnreadable),
            ledger: .unopenable,
            orderCount: .init(entity: .order, legacyCount: 121, sharedCount: nil),
            issuesContent: .unavailable
        ),
    ]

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
        let report = MigrationReport(legacyRecordCounts: [.order: 120], ledger: .missing)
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

    // spectra-scenario: migration-diagnostics / The shared database cannot be read
    /// 驗證兩個區段分得出讀不到、還沒有內容與有內容，沒有完成的匯入不顯示共用資料庫的筆數
    ///
    /// - Parameter contentCase: 模式、共用資料庫的紀錄與預期的內容
    @Test(arguments: MigrationStatusFeatureTests.contentCases)
    func countsContent_各種模式與紀錄_分辨讀不到與沒有內容(contentCase: ContentCase) {
        // Given
        let state = MigrationStatusFeature.State(
            mode: contentCase.mode,
            report: MigrationReport(
                legacyRecordCounts: [.order: 121],
                ledger: contentCase.ledger
            )
        )

        // When
        let countsContent = state.countsContent

        // Then
        #expect(state.issuesContent == contentCase.issuesContent)
        guard let orderCount = contentCase.orderCount else {
            #expect(countsContent == .empty)
            return
        }
        guard case .items(let counts) = countsContent else {
            Issue.record("預期列出筆數，實際是 \(countsContent)")
            return
        }

        #expect(counts.map(\.entity) == DatasetEntity.allCases)
        #expect(counts.contains(orderCount))
    }

    /// 驗證還沒讀出內容時，兩個區段都是讀不到，不說成沒有問題
    @Test
    func issuesContent_還沒讀出內容_兩個區段都讀不到() {
        // Given
        let state = MigrationStatusFeature.State(mode: .importing, report: nil)

        // When
        let issuesContent = state.issuesContent

        // Then
        #expect(issuesContent == .unavailable)
        #expect(state.countsContent == .unavailable)
    }

    /// 驗證畫面出現後依序收到每個模式，匯入期間保留原本的內容，結束後才重讀
    @Test
    func task_引擎從匯入中變成完成_結束後才重讀內容() async {
        // Given
        let (modes, continuation) = AsyncStream.makeStream(of: MigrationMode.self)
        let reports = LockIsolated([
            MigrationReport(legacyRecordCounts: [.order: 120], ledger: .missing),
            MigrationReport(legacyRecordCounts: [.order: 121], ledger: .missing),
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
            $0.report = MigrationReport(legacyRecordCounts: [.order: 120], ledger: .missing)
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
            $0.report = MigrationReport(legacyRecordCounts: [.order: 121], ledger: .missing)
        }
        continuation.finish()
        await store.finish()
    }

    /// 驗證兩個視窗都在顯示時，關掉其中一個，另一個仍然收到之後的模式
    @Test
    func task_兩個視窗關掉其中一個_另一個繼續收到模式() async {
        // Given
        let streams = [
            AsyncStream.makeStream(of: MigrationMode.self),
            AsyncStream.makeStream(of: MigrationMode.self),
        ]
        let pendingModes = LockIsolated(streams.map(\.stream))
        let report = MigrationReport(legacyRecordCounts: [.order: 120], ledger: .missing)
        let store = TestStore(initialState: MigrationStatusFeature.State()) {
            MigrationStatusFeature()
        } withDependencies: {
            $0.migrationService.modes = {
                pendingModes.withValue {
                    $0.removeFirst()
                }
            }
            $0.migrationService.report = { report }
        }
        await store.send(.view(.task))
        let secondWindow = await store.send(.view(.task))

        // When
        await secondWindow.cancel()

        // Then
        for stream in streams {
            stream.continuation.yield(.imported)
        }
        await store.receive(\.modeReceived) {
            $0.mode = .imported
        }
        await store.receive(\.reportResponse) {
            $0.report = report
        }
        for stream in streams {
            stream.continuation.finish()
        }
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
        for _ in 1...3 {
            let assembly = device.makeAssembly()
            let service = assembly.makeRuntime().service
            await service.prepare()
            service.send(.importLegacyStore)
            await service.prepare()
            try await assembly.environment.close()
        }
        let assembly = device.makeAssembly()
        let service = assembly.makeRuntime().service
        await service.prepare()
        let failuresBeforeRecheck = await service.report().ledger.status?.consecutiveImportFailures
        let store = makeStore(service: service)

        // When
        await store.send(.view(.recheckButtonTapped))

        // Then
        await store.finish()
        await service.prepare()
        #expect(failuresBeforeRecheck == 3)
        #expect(await service.report().ledger.status?.consecutiveImportFailures == 1)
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
        let service = assembly.makeRuntime().service
        await service.prepare()
        let store = makeStore(service: service)

        // When
        await store.send(.view(.recheckButtonTapped))
        await store.send(.view(.recheckButtonTapped))

        // Then
        await store.finish()
        await service.prepare()
        #expect(device.summaries.map(\.outcome) == [.completed])
        #expect(await service.report().ledger.status?.recordCounts[.order] == 1)
        try await assembly.environment.close()
        try device.remove()
    }
}

// MARK: - Nested Types

extension MigrationStatusFeatureTests {

    /// 模式與共用資料庫的紀錄，以及兩個區段預期的內容
    struct ContentCase: Sendable {

        /// 引擎的模式
        let mode: MigrationMode

        /// 共用資料庫的讀取結果
        let ledger: SharedLedgerAccess

        /// 預期的訂單筆數；筆數區段只顯示說明時為 `nil`
        let orderCount: MigrationStatusFeature.State.RecordCount?

        /// 預期的問題區段內容
        let issuesContent: MigrationStatusFeature.State.SectionContent<MigrationIssue>
    }
}

// MARK: - Private Method

private extension MigrationStatusFeatureTests {

    /// 組出訂單有 120 筆的共用資料庫紀錄
    ///
    /// - Parameters:
    ///   - isImportCompleted: 匯入是否完成
    ///   - issues: 記錄過的問題
    /// - Returns: 讀得出狀態的讀取結果
    nonisolated static func makeLedger(
        isImportCompleted: Bool,
        issues: [MigrationIssue] = []
    ) -> SharedLedgerAccess {
        .readable(
            SharedLedgerStatus(
                importCompletedAt: isImportCompleted ? EpochMilliseconds(1_000) : nil,
                lastImportOutcome: nil,
                consecutiveImportFailures: 0,
                switchedAt: nil,
                landedAt: nil,
                recordCounts: [.order: 120],
                issues: issues
            )
        )
    }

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
