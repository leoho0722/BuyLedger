//
//  BLUITestHarnessSeedingTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2027/1/2.
//

import BuyLedgerShared
import BuyLedgerSharedData
import BuyLedgerSharedDebugSupport
import Foundation
import Testing

@testable import BuyLedger

#if DEBUG

/// UI 測試的種子寫進共用資料庫的單元測試
///
/// - Note: UI 測試的檔案在固定的位置，所以依序執行，每個測試結束時刪除
@Suite(.serialized)
@MainActor
struct BLUITestHarnessSeedingTests {

    // spectra-scenario: ui-test-launch-harness / A default UI test launch
    /// 驗證有種子時寫進 UI 測試自己的資料庫
    ///
    /// - Throws: 讀取帳本、關閉共用物件或刪除目錄失敗時丟出錯誤
    @Test("有種子時寫進 UI 測試的資料庫")
    func seedLedgerIfNeeded_有種子_寫進資料庫() async throws {
        try await withEnvironment(seed: "minimalOrders") { environment, harness in
            // When
            await harness.seedLedgerIfNeeded(in: environment)

            // Then
            let ledger = KotlinReference(environment.object.orderLedger())
            let fetchedOrders = try await ledger.object.fetchOrders()
            guard case .loaded(let orders) = fetchedOrders.sealedType() else {
                Issue.record("讀不到寫入的種子：\(fetchedOrders)")
                return
            }
            #expect(orders.value.orders.count == 3)
        }
    }

    // spectra-scenario: ui-test-launch-harness / A test that needs a new installation
    /// 驗證空的種子不建立資料庫，之後和第一次安裝走相同的路徑
    ///
    /// - Throws: 關閉共用物件或刪除目錄失敗時丟出錯誤
    @Test("空的種子不建立資料庫")
    func seedLedgerIfNeeded_空的種子_不建立資料庫() async throws {
        try await withEnvironment(seed: "empty") { environment, harness in
            // When
            await harness.seedLedgerIfNeeded(in: environment)

            // Then
            #expect(!environment.object.launchLedger().hasDatabaseFile())
        }
    }

    // spectra-scenario: ui-test-launch-harness / Relaunching with a file-based store
    /// 驗證已經有資料庫檔案時不寫入，即使打不開也保留原本的內容
    ///
    /// - Throws: 存取檔案、關閉共用物件或刪除目錄失敗時丟出錯誤
    @Test("已經有資料庫檔案時不寫入")
    func seedLedgerIfNeeded_已有資料庫檔案_保留原本的內容() async throws {
        try await withEnvironment(seed: "minimalOrders") { environment, harness in
            // Given
            let databaseURL = harness.configuration.databaseURL
            let content = Data("not a database".utf8)
            try FileManager.default.createDirectory(
                at: databaseURL.deletingLastPathComponent(),
                withIntermediateDirectories: true
            )
            try content.write(to: databaseURL)

            // When
            await harness.seedLedgerIfNeeded(in: environment)

            // Then
            #expect(try Data(contentsOf: databaseURL) == content)
        }
    }
}

// MARK: - Private Method

private extension BLUITestHarnessSeedingTests {

    /// 以 UI 測試的檔案位置建立共用物件後執行測試，前後都刪除目錄
    ///
    /// - Parameters:
    ///   - seed: 種子組合的名稱
    ///   - body: 使用共用物件與啟動 harness 的測試
    /// - Throws: `body`、關閉共用物件或刪除目錄失敗時丟出錯誤
    func withEnvironment(
        seed: String,
        _ body: (KotlinReference<SharedEnvironment>, BLUITestHarness) async throws -> Void
    ) async throws {
        let configuration = BLUITestConfiguration(
            arguments: ["-BLUITest", "-BLUITestSeed", seed]
        )
        let locations = configuration.launchFileLocations
        try removeDirectory(locations.rootDirectory)
        let environment = KotlinReference(
            makeSharedEnvironment(
                configuration: SharedConfiguration(
                    databaseDirectory: locations.databaseDirectory.path,
                    photosDirectory: locations.photosDirectory.path,
                    clockEpochMillis: nil,
                    allowsCustomAIModels: false
                ),
                bindings: SharedLedgerTestSupport().makeBindings()
            )
        )
        try await body(environment, BLUITestHarness(configuration: configuration))
        try await environment.object.close()
        try removeDirectory(locations.rootDirectory)
    }

    /// 刪除目錄；不在時不處理
    ///
    /// - Parameter url: 目錄的位置
    /// - Throws: 刪除失敗時丟出錯誤
    func removeDirectory(_ url: URL) throws {
        guard FileManager.default.fileExists(atPath: url.path) else {
            return
        }

        try FileManager.default.removeItem(at: url)
    }
}

#endif
