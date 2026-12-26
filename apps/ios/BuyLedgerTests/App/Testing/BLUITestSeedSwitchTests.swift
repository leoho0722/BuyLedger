//
//  BLUITestSeedSwitchTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/24.
//

import BuyLedgerShared
import Foundation
import SwiftData
import Testing

@testable import BuyLedger

#if DEBUG

/// 每一種 UI 測試種子在預設啟動切換到共用資料庫的單元測試
struct BLUITestSeedSwitchTests {

    // spectra-scenario: ui-test-launch-harness / Seeded orders appear with the shared database as primary
    /// 驗證每一種種子在準備結束時都已切換，兩個資料庫的筆數與內容相同，也沒有記錄問題
    ///
    /// - Parameter profile: 要寫入的種子組合
    /// - Throws: 建立裝置、寫入種子、關閉共用資料庫或刪除目錄失敗時丟出錯誤
    @Test(.timeLimit(.minutes(1)), arguments: BLUITestSeedProfile.allCases)
    func prepare_各種種子組合_切換後兩邊相同(profile: BLUITestSeedProfile) async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [], isStoredInMemoryOnly: true)
        let context = ModelContext(device.container)
        BLUITestSeedData(context: context).seed(profile, referenceDate: TestEnvironment.fixedNow)
        try context.save()
        let configuration = BLUITestConfiguration(
            arguments: ["-BLUITest", "-BLUITestSeed", profile.rawValue]
        )
        let assembly = await device.makeAssembly(
            buildPrimaryStore: BLUITestHarness.primaryStore(
                ofBuild: .shared,
                configuration: configuration
            )
        )
        let service = await BLUITestHarness.applyMigrationPolicy(
            to: assembly.makeRuntime().service,
            configuration: configuration
        )

        // When
        await service.finishPreparing()

        // Then
        let status = await service.refreshedStatus()
        let report = try #require(status.report)
        let ledger = try #require(report.ledger.status)
        #expect(status.gate == .ready)
        #expect(status.mode == .sharedPrimary)
        #expect(report.primary.store == .shared)
        #expect(report.primary.writeBack == .active)
        #expect(report.legacyRecordCounts == ledger.recordCounts)
        #expect(ledger.shadow.lastCheckOutcome == .matched)
        #expect(ledger.issues.isEmpty)
        // 主內容出現之後再要求比對也不會改變狀態頁
        service.send(.compareStoresDaily)
        await service.waitUntilIdle()
        #expect(await service.refreshedStatus() == status)
        try await assembly.environment.close()
        try device.remove()
    }
}

#endif
