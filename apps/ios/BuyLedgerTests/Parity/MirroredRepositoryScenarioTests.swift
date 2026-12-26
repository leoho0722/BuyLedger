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

/// 切換後以三個正式的 Service 執行對照檔的操作，確認寫回 SwiftData 之後兩個資料庫相同
struct MirroredRepositoryScenarioTests {

    // MARK: - Properties

    /// 每個可以匯入的讀寫情境的名稱；兩個排除的情境一開始就有同名的開團，匯入時會中止而不會切換
    static let scenarioNames = RepositoryScenariosParity().cases.map(\.name).filter { name in
        !["campaigns sharing an open date", "removing one of two same named campaigns"]
            .contains(name)
    }

    // spectra-scenario: primary-store-switch / Interleaved writes from both paths
    // spectra-scenario: primary-store-switch / Replacing the photo of an order
    /// 驗證每一個操作寫回時都沒有不同，全部完成後讀取的結果與帳本的雜湊也相同
    ///
    /// - Parameters:
    ///   - scenarioName: 情境的名稱
    ///   - alternatesPaths: 操作是否輪流從 Service 與共用模組送出，否則都從 Service 送出
    /// - Throws: 建立或使用任何一個資料庫失敗時丟出錯誤
    @Test(.timeLimit(.minutes(1)), arguments: scenarioNames, [false, true])
    func run_切換後執行情境的操作_兩個資料庫相同(
        scenarioName: String,
        alternatesPaths: Bool
    ) async throws {
        // Given
        let scenario = try #require(
            RepositoryScenariosParity().cases.first { $0.name == scenarioName }?.input
        )
        let directory = try TemporaryLedgerDirectory()
        let container = try scenario.dataset.makeContainer()
        let database = BuyLedgerDatabase(modelContainer: container, storeLocation: .inMemory)
        let environment = KotlinReference(SharedLedgerTestSupport.makeEnvironment(in: directory))
        let runtime = MigrationAssembly(
            buildPrimaryStore: .shared,
            environment: environment.object,
            locations: directory.locations,
            database: database,
            legacyStore: .inMemory,
            appVersion: "2.7.0 (1)",
            calendar: TestEnvironment.fixedCalendar(),
            now: { MigrationTestDevice.launchTime },
            makeUUID: { UUID() },
            monthlyFormulaProbe: DashboardFormulaProbe(monthlyGoal: 0).probe,
            recordSummary: { _ in },
            writeBackPriority: .userInitiated
        ).makeRuntime()
        await runtime.service.finishPreparing()
        #expect(await runtime.service.currentStatus().mode == .sharedPrimary)

        let mirroring = runtime.mirroring
        let orders = OrderMirror(
            database: database,
            environment: environment,
            mirroring: mirroring,
            makeUUID: { UUID() }
        )
        let campaigns = CampaignMirror(
            database: database,
            environment: environment,
            mirroring: mirroring
        )
        let lookups = LookupMirror(
            database: database,
            environment: environment,
            mirroring: mirroring
        )
        let serviceRunner = RepositoryScenarioRunner(
            orderService: SharedOrderAdapter(
                environment: environment,
                makeUUID: { UUID() },
                writeRunner: mirroring.writeRunner,
                requestPhotoRepair: mirroring.requestPhotoRepair
            ).service,
            campaignService: SharedCampaignAdapter(
                environment: environment,
                writeRunner: mirroring.writeRunner
            ).service,
            lookupService: SharedLookupAdapter(
                environment: environment,
                writeRunner: mirroring.writeRunner
            ).service
        )
        let sharedRunner = RepositoryScenarioRunner(
            orderService: SharedOrderAdapter(
                environment: environment,
                makeUUID: { UUID() }
            ).service,
            campaignService: SharedCampaignAdapter(environment: environment).service,
            lookupService: SharedLookupAdapter(environment: environment).service
        )

        // When
        for (index, operation) in scenario.operations.enumerated() {
            let usesSharedModule = alternatesPaths && !index.isMultiple(of: 2)
            _ = try await (usesSharedModule ? sharedRunner : serviceRunner).run(operation)
        }
        await mirroring.coordinator.waitUntilIdle()

        // Then
        #expect(mirroring.coordinator.permission == .shadow)
        #expect(mirroring.coordinator.suspicion == nil)
        let issues = await runtime.service.refreshedStatus().report?.ledger.status?.issues
        #expect(issues?.filter { $0.code != "missingReference" } == [])
        for probe in orders.readProbes + campaigns.readProbes + lookups.readProbes {
            let compareSecondary = try await probe.readPrimary()
            #expect(await compareSecondary() == .same, "讀取 \(probe.operationName)")
        }

        let snapshot = try LegacyLedgerSnapshot(includingPhotoHashesIn: container)
        let legacyReport = LedgerDatasetChecksum(snapshot: snapshot).report()
        let sharedReport = try await makeSharedReport(from: environment)
        #expect(sharedReport.records.map(\.sha256) == legacyReport.records.map(\.sha256))
        #expect(sharedReport.checksum == legacyReport.checksum)

        runtime.service.send(.compareStores)
        let shadow = try #require(
            await runtime.service.refreshedStatus().report?.ledger.status?.shadow
        )
        #expect(shadow.mismatchCount == 0)
        #expect(shadow.lastCheckOutcome == .matched)
        try await environment.object.close()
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
