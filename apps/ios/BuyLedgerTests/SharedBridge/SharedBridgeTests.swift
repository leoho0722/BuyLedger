//
//  SharedBridgeTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/23.
//

import BuyLedgerShared
import BuyLedgerSharedData
import BuyLedgerSharedMigration
import Foundation
import KotlinStdlib
import Testing

@testable import BuyLedger

/// Swift 端呼叫共用 Kotlin 程式碼的單元測試；讀寫帳本的入口在 `SharedLedgerBridgeTests`
struct SharedBridgeTests {

    // spectra-scenario: kmp-shared-module / Calling the entry function twice
    // spectra-scenario: kmp-shared-module / The test bundle calls the entry function after the app code
    // spectra-scenario: kmp-shared-module / Two tests need different clocks
    /// 驗證 App 建立全域容器後，測試端再次建立會得到失敗結果、行程不中斷，而且 App 的時鐘不受後來的設定與獨立環境影響
    ///
    /// - Note: 第一次由 App 模組呼叫，測試 bundle 若另外連結一份 Kotlin 程式碼，第二次會變成建立成功；
    ///   全域容器在同一個行程只能建立一次，相關斷言都放在這個測試
    /// - Throws: 暫存目錄建立或刪除失敗時丟出錯誤
    @Test
    func initKoin_App建立後再呼叫_回傳已建立而且容器仍可使用() throws {
        // Given
        let referenceMilliseconds: Int64 = 1_700_000_000_000
        let directory = try TemporaryLedgerDirectory()
        var platform = AppPlatform.unset
        platform.migrationFileLocations = directory.locations
        let configurator = AppLaunchConfigurator(platform: platform, mode: .unitTest)

        // When
        let results = [
            configurator.startSharedContainer(bindings: SharedLedgerTestSupport().makeBindings()),
            initKoin(
                configuration: directory.configuration(clockEpochMillis: 1_000),
                bindings: SharedLedgerTestSupport().makeBindings()
            ),
        ]
        let environment = SharedLedgerTestSupport().makeEnvironment(
            in: directory,
            clockEpochMillis: 2_000
        )
        let appTime = appSharedEnvironment().clock().now().toEpochMilliseconds()

        // Then
        #expect(results == [.STARTED, .ALREADY_STARTED])
        #expect(environment.clock().now().toEpochMilliseconds() == 2_000)
        #expect(appTime > referenceMilliseconds)
        try directory.remove()
    }

    // spectra-scenario: kmp-shared-module / Two tests need different clocks
    /// 驗證兩個獨立環境各自回傳自己的固定時間
    ///
    /// - Throws: 暫存目錄建立或刪除失敗時丟出錯誤
    @Test
    func makeSharedEnvironment_不同的固定時間_各自回傳自己的時間() throws {
        // Given
        let directory = try TemporaryLedgerDirectory()
        let environments = [Int64(1_000), 2_000].map { milliseconds in
            makeSharedEnvironment(
                configuration: directory.configuration(clockEpochMillis: milliseconds),
                bindings: SharedLedgerTestSupport().makeBindings()
            )
        }

        // When
        let times = environments.map { $0.clock().now().toEpochMilliseconds() }

        // Then
        #expect(times == [1_000, 2_000])
        try directory.remove()
    }

    // spectra-scenario: kmp-shared-module / Two environments with their own reporter
    /// 驗證第一個環境的畫面 Store 出錯時，只有第一個環境的回報物件收到
    ///
    /// - Throws: 暫存目錄建立、關閉環境或刪除目錄失敗時丟出錯誤
    @Test("兩個環境各自的錯誤回報互不影響")
    @MainActor
    func makeSharedEnvironment_兩個回報物件_錯誤只送到自己的環境() async throws {
        // Given
        let directory = try TemporaryLedgerDirectory()
        let reporters = [RecordingStoreFaultReporter(), RecordingStoreFaultReporter()]
        let environments = reporters.map { reporter in
            KotlinReference(
                SharedLedgerTestSupport().makeEnvironment(in: directory, reporter: reporter)
            )
        }

        // When
        triggerStoreReducerFault(environment: environments[0].object)

        // Then
        #expect(reporters.map(\.kindNames) == [["REDUCER_FAILED"], []])
        for environment in environments {
            try await environment.object.close()
        }
        try directory.remove()
    }

    /// 驗證沒有寫入中的副作用時，等待寫入直接返回
    ///
    /// - Throws: 暫存目錄建立、關閉環境或刪除目錄失敗時丟出錯誤
    @Test("沒有寫入中的副作用時，waitForCommits 直接返回", .timeLimit(.hangLimit))
    func waitForCommits_沒有寫入中的副作用_直接返回() async throws {
        // Given
        let directory = try TemporaryLedgerDirectory()
        let environment = KotlinReference(SharedLedgerTestSupport().makeEnvironment(in: directory))
        var actualError: (any Error)?

        // When
        do {
            try await environment.object.waitForCommits()
        } catch {
            actualError = error
        }

        // Then
        #expect(actualError == nil)
        try await environment.object.close()
        try directory.remove()
    }

    /// 驗證共用模組記錄的問題代碼不變；代碼保存在資料庫，改名後舊的紀錄就找不到說明
    @Test
    func sharedFindingCodes_全部的代碼_維持已保存的寫法() {
        // When
        let codes = sharedFindingCodes()

        // Then
        #expect(
            codes == [
                "checksumMismatch",
                "checksumUnavailable",
                "constraintViolation",
                "invalidValue",
                "writeFailed",
                "photoFailed",
                "migrationMetaLost",
            ]
        )
    }

    /// 驗證關閉環境之後，暫存目錄可以刪除
    ///
    /// - Throws: 關閉環境或刪除目錄失敗時丟出錯誤
    @Test
    func close_獨立環境_之後可以刪除暫存目錄() async throws {
        // Given
        let directory = try TemporaryLedgerDirectory()
        let environment = SharedLedgerTestSupport().makeEnvironment(in: directory)

        // When
        try await environment.close()
        try directory.remove()

        // Then
        #expect(!FileManager.default.fileExists(atPath: directory.locations.rootDirectory.path))
    }

    // spectra-scenario: kmp-shared-module / Calling every accessor on iOS
    /// 驗證遷移用的三個物件都取得到，匯入中途放棄後資料庫裡沒有資料
    ///
    /// - Throws: 呼叫共用物件或刪除目錄失敗時丟出錯誤
    @Test
    func sharedEnvironment_遷移物件_可以開啟匯入與放棄() async throws {
        // Given
        let directory = try TemporaryLedgerDirectory()
        let environment = SharedLedgerTestSupport().makeEnvironment(in: directory)
        let ledger = environment.migrationLedger()
        let session = environment.makeLegacyImportSession()

        // When
        let resultBeforeImport = try await ledger.open()
        let beginOutcome = try await session.begin()
        let stepOutcome = try await session.appendCampaigns(
            campaigns: [
                SharedData.RawCampaign(
                    id: "C1",
                    name: "Spring",
                    openDateEpochMillis: 1_000,
                    closeDateEpochMillis: nil,
                    status: "ongoing",
                    settledDateEpochMillis: nil,
                    notes: ""
                ),
            ]
        )
        let abortOutcome = try await session.abort(reason: .EXPORT)
        let status = try #require(try await ledger.status())
        let moveResult = try await environment.ledgerReset().moveAside(
            targetName: "moved",
            retirement: nil
        )

        // Then
        guard case .missing = resultBeforeImport.sealedType() else {
            Issue.record("還沒有匯入卻開啟了共用資料庫")
            return
        }
        #expect(beginOutcome == nil)
        #expect(stepOutcome == nil)
        #expect(abortOutcome == .EXPORT_FAILED)
        #expect(status.importLastOutcome == .EXPORT_FAILED)
        #expect(status.importConsecutiveFailures == 1)
        #expect(status.recordCounts.campaigns == 0)
        #expect(moveResult == .MOVED)
        try await environment.close()
        try directory.remove()
    }

    /// 驗證沒有共用資料庫時可以建立空的，並記下沒有 SwiftData 資料與選擇以空白開始的時間
    ///
    /// - Throws: 呼叫共用物件或刪除目錄失敗時丟出錯誤
    @Test
    func sharedEnvironment_建立空白帳本_記下兩種開始方式() async throws {
        // Given
        let directory = try TemporaryLedgerDirectory()
        let environment = SharedLedgerTestSupport().makeEnvironment(in: directory)
        let ledger = environment.migrationLedger()

        // When
        let isOpen = try await ledger.openOrCreate()
        let emptyStatus = try #require(try await ledger.status())
        let isAbsenceRecorded = try await ledger.markLegacyStoreAbsent()
        let isStartRecorded = try await ledger.markStartedEmpty()
        let status = try #require(try await ledger.status())

        // Then
        #expect(isOpen)
        #expect(emptyStatus.legacyStoreAbsentAtEpochMillis == nil)
        #expect(emptyStatus.startedEmptyAtEpochMillis == nil)
        #expect(isAbsenceRecorded)
        #expect(isStartRecorded)
        #expect(status.legacyStoreAbsentAtEpochMillis != nil)
        #expect(status.startedEmptyAtEpochMillis != nil)
        #expect(status.recordCounts.orders == 0)
        try await environment.close()
        try directory.remove()
    }
}
