//
//  SharedBridgeTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/23.
//

import BuyLedgerShared
import BuyLedgerSharedData
import Foundation
import KotlinStdlib
import Testing

@testable import BuyLedger

/// Swift 端呼叫共用 Kotlin 程式碼的單元測試；讀寫帳本的入口在 `SharedLedgerBridgeTests`
struct SharedBridgeTests {

    // MARK: - Properties

    /// 共用模組環境與綁定的建立方式
    private let sharedSupport = SharedLedgerTestSupport()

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
        platform.launchFileLocations = LaunchFileLocations(
            rootDirectory: directory.locations.rootDirectory
        )
        let configurator = AppLaunchConfigurator(platform: platform, mode: .unitTest)

        // When
        let results = [
            configurator.startSharedContainer(bindings: sharedSupport.makeBindings()),
            initKoin(
                configuration: directory.configuration(clockEpochMillis: 1_000),
                bindings: sharedSupport.makeBindings()
            ),
        ]
        let environment = sharedSupport.makeEnvironment(in: directory, clockEpochMillis: 2_000)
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
                bindings: sharedSupport.makeBindings()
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
            KotlinReference(sharedSupport.makeEnvironment(in: directory, reporter: reporter))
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
        let environment = KotlinReference(sharedSupport.makeEnvironment(in: directory))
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
        let environment = sharedSupport.makeEnvironment(in: directory)

        // When
        try await environment.close()
        try directory.remove()

        // Then
        #expect(!FileManager.default.fileExists(atPath: directory.locations.rootDirectory.path))
    }
}
