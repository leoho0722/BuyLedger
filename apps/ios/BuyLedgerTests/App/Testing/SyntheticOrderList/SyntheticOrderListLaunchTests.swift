//
//  SyntheticOrderListLaunchTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerShared
import Testing

@testable import BuyLedger

/// `SyntheticOrderListLaunch` 的測試，確認只有啟動參數要求時才取代主內容
@MainActor
struct SyntheticOrderListLaunchTests {

    /// 驗證 UI 測試模式帶入旗標時建立 Store
    ///
    /// - Throws: 建立或關閉共用物件失敗時丟出錯誤
    @Test("啟動參數要求時建立 Store")
    func makeHandle_帶合成訂單清單旗標_回傳handle() async throws {
        // Given
        let directory = try TemporaryLedgerDirectory()
        let environment = KotlinReference(SharedLedgerTestSupport.makeEnvironment(in: directory))
        let configuration = BLUITestConfiguration(
            arguments: ["-BLUITest", "-BLUITestSyntheticOrderList"]
        )

        // When
        let handle = SyntheticOrderListLaunch(configuration: configuration)
            .makeHandle(environment: environment.object)

        // Then
        #expect(handle?.host.viewState.note == "已付訂金")
        _ = handle?.close()
        try await environment.object.close()
        try directory.remove()
    }

    /// 驗證沒有帶旗標，或不是 UI 測試模式時不建立 Store
    ///
    /// - Parameter arguments: 啟動參數
    /// - Throws: 建立或關閉共用物件失敗時丟出錯誤
    @Test("啟動參數沒有要求時不建立 Store", arguments: [
        ["-BLUITest"],
        ["-BLUITestSyntheticOrderList"],
    ])
    func makeHandle_沒有要求_回傳nil(arguments: [String]) async throws {
        // Given
        let directory = try TemporaryLedgerDirectory()
        let environment = KotlinReference(SharedLedgerTestSupport.makeEnvironment(in: directory))
        let configuration = BLUITestConfiguration(arguments: arguments)

        // When
        let handle = SyntheticOrderListLaunch(configuration: configuration)
            .makeHandle(environment: environment.object)

        // Then
        #expect(handle == nil)
        try await environment.object.close()
        try directory.remove()
    }
}
