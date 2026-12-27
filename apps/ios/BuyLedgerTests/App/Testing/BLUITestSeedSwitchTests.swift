//
//  BLUITestSeedSwitchTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/24.
//

import BuyLedgerShared
import BuyLedgerSharedData
import Foundation
import SwiftData
import Testing

@testable import BuyLedger

#if DEBUG

/// UI 測試的種子直接寫進共用資料庫，以及由 SwiftData 匯入後切換的單元測試
///
/// - Note: 準備沒有結束時關卡的串流不會結束，以時間上限讓測試失敗
@Suite(.timeLimit(.hangLimit))
struct BLUITestSeedSwitchTests {

    // spectra-scenario: ui-test-launch-harness / A default UI test launch
    /// 驗證沒有指定遷移時種子直接寫進共用資料庫，不開啟 SwiftData，主內容出現之後要求匯入也不會執行
    ///
    /// - Throws: 建立裝置、關閉共用資料庫或刪除目錄失敗時丟出錯誤
    @Test("沒有指定遷移時種子直接寫進共用資料庫，不匯入也不切換")
    func prepare_沒有指定遷移_直接寫入而不匯入也不切換() async throws {
        // Given
        let device = try MigrationTestDevice()
        let launch = await makeLaunch(on: device, seeding: .minimalOrders)

        // When
        let gate = await launch.service.finishPreparing()
        // 主內容出現之後 App 都會送出這件工作
        launch.service.send(.cleanUpAfterLaunch)
        await launch.service.waitUntilIdle()

        // Then
        let status = await launch.service.refreshedStatus()
        let report = try #require(status.report)
        let ledger = try #require(report.ledger.status)
        #expect(gate == .ready)
        #expect(status.mode == .sharedPrimary)
        #expect(report.switchedAt != nil)
        #expect(report.switchedAt == device.state?.switchedAt)
        #expect(ledger.recordCounts[.order] == 3)
        #expect(ledger.importedRecordCounts == nil)
        #expect(ledger.retirement == device.state?.retirement)
        #expect(ledger.issues.isEmpty)
        #expect(report.legacyRecordCounts == nil)
        #expect(device.legacyStoreOpenings == [0])
        #expect(device.allSummaries.isEmpty)
        try await launch.environment.object.close()
        try device.remove()
    }

    // spectra-scenario: ui-test-launch-harness / A migration scenario
    /// 驗證指定要切換時，每一種種子在準備結束時都已匯入並切換，兩個資料庫的筆數與內容相同，也沒有記錄問題
    ///
    /// - Parameter profile: 要寫入的種子組合
    /// - Throws: 建立裝置、寫入種子、關閉共用資料庫或刪除目錄失敗時丟出錯誤
    @Test("指定要切換時每一種種子都先匯入再切換", arguments: BLUITestSeedProfile.allCases)
    func prepare_各種種子組合_切換後兩邊相同(profile: BLUITestSeedProfile) async throws {
        // Given
        let device = try makeDevice(seededWith: profile)
        let launch = await makeLaunch(on: device, seeding: profile, migration: "switched")

        // When
        await launch.service.finishPreparing()

        // Then
        let status = await launch.service.refreshedStatus()
        let report = try #require(status.report)
        let ledger = try #require(report.ledger.status)
        #expect(status.gate == .ready)
        #expect(status.mode == .sharedPrimary)
        #expect(report.switchedAt != nil)
        #expect(report.switchedAt == device.state?.switchedAt)
        #expect(report.legacyRecordCounts == ledger.recordCounts)
        #expect(ledger.importedRecordCounts == ledger.recordCounts)
        #expect(ledger.retirement == device.state?.retirement)
        #expect(ledger.retirement?.isLegacyStoreBehind == false)
        #expect(ledger.issues.isEmpty)
        // 主內容出現之後再要求重新檢查也不會改變狀態頁
        launch.service.send(.refreshReport)
        await launch.service.waitUntilIdle()
        #expect(await launch.service.refreshedStatus() == status)
        try await launch.environment.object.close()
        try device.remove()
    }

    // spectra-scenario: ui-test-launch-harness / One profile seeded both ways
    /// 驗證同一組種子直接寫進共用資料庫，和放進 SwiftData 再匯入的內容相同
    ///
    /// - Parameter profile: 要寫入的種子組合
    /// - Throws: 建立裝置、寫入種子、讀取或關閉共用資料庫、刪除目錄失敗時丟出錯誤
    @Test("同一組種子直接寫入與匯入的內容相同", arguments: BLUITestSeedProfile.allCases)
    func prepare_同一組種子_直接寫入與匯入的內容相同(profile: BLUITestSeedProfile) async throws {
        // Given
        let directDevice = try MigrationTestDevice()
        let importedDevice = try makeDevice(seededWith: profile)
        let directLaunch = await makeLaunch(on: directDevice, seeding: profile)
        let importedLaunch = await makeLaunch(
            on: importedDevice,
            seeding: profile,
            migration: "switched"
        )

        // When
        let directGate = await directLaunch.service.finishPreparing()
        let importedGate = await importedLaunch.service.finishPreparing()

        // Then
        let direct = try await readContent(of: directLaunch.environment)
        let imported = try await readContent(of: importedLaunch.environment)
        let importedChecksum = try #require(imported.checksum)
        #expect([directGate, importedGate] == [.ready, .ready])
        // 先列出不同的紀錄與欄位，checksum 不同時才看得出原因
        #expect(try LedgerDifference.find(legacy: imported.side, shared: direct.side) == [])
        #expect(direct.checksum == importedChecksum)
        #expect(directDevice.summaries.isEmpty)
        #expect(importedDevice.summaries.count == 1)
        try await directLaunch.environment.object.close()
        try await importedLaunch.environment.object.close()
        try directDevice.remove()
        try importedDevice.remove()
    }
}

// MARK: - Nested Types

private extension BLUITestSeedSwitchTests {

    /// 套用 UI 測試啟動參數的一次啟動
    struct Launch {

        /// 這次啟動的共用物件
        let environment: KotlinReference<SharedEnvironment>

        /// 這次啟動的遷移服務
        let service: MigrationService
    }

    /// 共用資料庫的內容
    struct Content {

        /// 讀過每張照片的內容後計算的 checksum，有照片遺失或毀損時為 `nil`
        let checksum: String?

        /// 逐筆的雜湊，供找出不同的紀錄與欄位
        let side: LedgerDifference.Side
    }
}

// MARK: - Private Method

private extension BLUITestSeedSwitchTests {

    /// 建立 SwiftData 已經放好種子的裝置，日期由裝置的啟動時間推導
    ///
    /// - Parameter profile: 要寫入的種子組合
    /// - Returns: 還沒啟動過的裝置
    /// - Throws: 建立目錄或寫入種子失敗時丟出錯誤
    func makeDevice(seededWith profile: BLUITestSeedProfile) throws -> MigrationTestDevice {
        let device = try MigrationTestDevice(inserting: [], isStoredInMemoryOnly: true)
        let context = ModelContext(device.container)
        BLUITestSeedData(context: context).seed(
            profile,
            referenceDate: MigrationTestDevice.launchTime
        )
        try context.save()
        return device
    }

    /// 以 UI 測試的啟動參數組裝一次啟動，和 App 進入點套用相同的測試行為
    ///
    /// - Parameters:
    ///   - device: 要啟動的裝置
    ///   - profile: 要寫入的種子組合
    ///   - migration: `-BLUITestMigration` 的值，`nil` 時不帶這個參數
    /// - Returns: 還沒開始準備的啟動
    func makeLaunch(
        on device: MigrationTestDevice,
        seeding profile: BLUITestSeedProfile,
        migration: String? = nil
    ) async -> Launch {
        let migrationArguments = migration.map { ["-BLUITestMigration", $0] } ?? []
        let configuration = BLUITestConfiguration(
            arguments: ["-BLUITest", "-BLUITestSeed", profile.rawValue] + migrationArguments
        )
        var assembly = device.makeAssembly()
        assembly.makeStateStore = await BLUITestHarness.stateStoreFactory(
            replacing: assembly.makeStateStore,
            now: assembly.now,
            configuration: configuration
        )
        let environment = KotlinReference(assembly.environment)
        let service = await BLUITestHarness.applyMigrationPolicy(
            to: assembly.makeRuntime().service,
            environment: environment,
            configuration: configuration
        )
        return Launch(environment: environment, service: service)
    }

    /// 讀出共用資料庫的內容與 checksum
    ///
    /// - Parameter environment: 共用物件
    /// - Returns: 整體的 checksum 與逐筆的雜湊
    /// - Throws: 讀取失敗時丟出錯誤
    func readContent(of environment: KotlinReference<SharedEnvironment>) async throws -> Content {
        let snapshot = try await LedgerSnapshotTestSupport.takeSnapshot(of: environment)
        let checksum = try await LedgerSnapshotTestSupport.sharedChecksum(
            of: snapshot,
            in: environment
        )
        let report = try await environment.object.ledgerInspector().report(
            snapshot: snapshot.object,
            damagedPhotos: []
        )
        return Content(
            checksum: checksum,
            side: try LedgerDifference.Side(shared: snapshot, records: report.records)
        )
    }
}

#endif
