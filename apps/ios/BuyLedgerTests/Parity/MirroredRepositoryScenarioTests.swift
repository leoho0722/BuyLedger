//
//  MirroredRepositoryScenarioTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/24.
//

import BuyLedgerShared
import BuyLedgerSharedData
import Foundation
import Testing

@testable import BuyLedger

/// 匯入帳本後以三個鏡像 Service 執行對照檔的操作，確認兩個資料庫一直相同
struct MirroredRepositoryScenarioTests {

    // MARK: - Properties

    /// 每個可以匯入的讀寫情境的名稱；兩個排除的情境一開始就有同名的開團，匯入時會中止而不會開始雙寫
    static let scenarioNames = RepositoryScenariosParity().cases.map(\.name).filter { name in
        !["campaigns sharing an open date", "removing one of two same named campaigns"]
            .contains(name)
    }

    // spectra-scenario: shadow-dual-write / Saving an order during the shadow period
    /// 驗證每一個操作在兩邊的回傳內容都相同，全部完成後讀取的結果與帳本的雜湊也相同
    ///
    /// - Parameters:
    ///   - scenarioName: 情境的名稱
    ///   - direction: 雙寫的方向
    /// - Throws: 建立或使用任何一個資料庫失敗時丟出錯誤
    @Test(.timeLimit(.minutes(1)), arguments: scenarioNames, MirrorDirection.allCases)
    func run_匯入後執行情境的操作_兩個資料庫相同(
        scenarioName: String,
        direction: MirrorDirection
    ) async throws {
        // Given
        let scenario = try #require(
            RepositoryScenariosParity().cases.first { $0.name == scenarioName }?.input
        )
        let directory = try TemporaryLedgerDirectory()
        let container = try scenario.dataset.makeContainer()
        let database = BuyLedgerDatabase(modelContainer: container, storeLocation: .inMemory)
        let runtime = MigrationAssembly(
            buildPrimaryStore: .swiftData,
            environment: makeSharedEnvironment(configuration: directory.configuration()),
            locations: directory.locations,
            database: database,
            legacyStore: .inMemory,
            appVersion: "2.7.0 (1)",
            calendar: TestEnvironment.fixedCalendar(),
            now: { MigrationTestDevice.launchTime },
            makeUUID: { UUID() },
            monthlyFormulaProbe: DashboardFormulaProbe(monthlyGoal: 0).probe,
            recordSummary: { _ in }
        ).makeRuntime()
        await runtime.service.finishPreparing()
        runtime.service.send(.importLegacyStore)
        await runtime.service.waitUntilIdle()
        #expect(await runtime.service.currentStatus().mode == .imported)
        await runtime.mirroring.coordinator.use(direction.primaryStore)

        let writes = MirroredWriteLog()
        let mirroring = LedgerMirroring(
            coordinator: runtime.mirroring.coordinator,
            environment: runtime.mirroring.environment,
            recordWrite: { operationName, outcome in
                writes.append(
                    MirroredWriteLog.Entry(operationName: operationName, outcome: outcome)
                )
            },
            requestPhotoRepair: { _ in }
        )
        let orders = OrderMirror(database: database, mirroring: mirroring, makeUUID: { UUID() })
        let campaigns = CampaignMirror(database: database, mirroring: mirroring)
        let lookups = LookupMirror(database: database, mirroring: mirroring)
        let runner = RepositoryScenarioRunner(
            orderService: orders.service,
            campaignService: campaigns.service,
            lookupService: lookups.service
        )

        // When
        for operation in scenario.operations {
            _ = try await runner.run(operation)
        }
        await mirroring.coordinator.waitUntilIdle()

        // Then
        #expect(mirroring.coordinator.permission == .shadow)
        #expect(mirroring.coordinator.suspicion == nil)
        #expect(writes.entries.filter { $0.outcome != .same } == [])
        for probe in orders.readProbes + campaigns.readProbes + lookups.readProbes {
            let compareSecondary = try await probe.readPrimary()
            #expect(await compareSecondary() == .same, "讀取 \(probe.operationName)")
        }

        let snapshot = try LegacyLedgerSnapshot(includingPhotoHashesIn: container)
        let legacyReport = LedgerDatasetChecksum(snapshot: snapshot).report()
        let sharedReport = try await makeSharedReport(from: mirroring.environment)
        #expect(sharedReport.records.map(\.sha256) == legacyReport.records.map(\.sha256))
        #expect(sharedReport.checksum == legacyReport.checksum)

        runtime.service.send(.compareStores)
        let shadow = try #require(
            await runtime.service.refreshedStatus().report?.ledger.status?.shadow
        )
        #expect(shadow.checkCount == 1)
        #expect(shadow.lastCheckOutcome == .matched)
        try await mirroring.environment.object.close()
        try directory.remove()
    }
}

// MARK: - Private Method

private extension MirroredRepositoryScenarioTests {

    /// 計算共用資料庫目前內容的雜湊
    ///
    /// - Parameter environment: 共用模組的物件
    /// - Returns: 整個帳本與每一筆紀錄的雜湊
    /// - Throws: 讀取失敗時丟出錯誤
    func makeSharedReport(
        from environment: KotlinReference<SharedEnvironment>
    ) async throws -> SharedData.RawDatasetReport {
        let inspector = KotlinReference(environment.object.ledgerInspector())
        guard case .loaded(let loaded) = try await inspector.object.takeSnapshot().sealedType()
        else {
            throw ParityFixtureError.invalidInput(reason: "讀不到共用資料庫的快照")
        }
        return try await inspector.object.report(
            snapshot: loaded.value.snapshot,
            damagedPhotos: []
        )
    }
}
