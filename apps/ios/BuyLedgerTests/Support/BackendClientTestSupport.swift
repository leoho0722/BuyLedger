//
//  BackendClientTestSupport.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/26.
//

import Foundation

@testable import BuyLedger

/// 建立連到假主機的 `BackendClient`，並讀取 App 與後端共用的回應樣本
enum BackendClientTestSupport {}

// MARK: - Internal Method

extension BackendClientTestSupport {

    /// 建立使用測試替身的正式實作
    ///
    /// - Parameters:
    ///   - host: 設定的主機名稱，`nil` 代表沒有設定
    ///   - httpClient: 作答的 HTTP client
    ///   - tokenSource: 取得 App Check token 的來源，預設每次都給出假 token
    /// - Returns: 不會連線的 `BackendClient`
    static func makeClient(
        host: String? = "backend.example.invalid",
        httpClient: MockHTTPClient,
        tokenSource: AppCheckTokenSource = AppCheckTestSupport.makeTokenSource()
    ) -> BackendClient {
        let configurationStore = MockAppConfigurationStore()
        if let host {
            configurationStore.stringResult = [BackendClient.hostConfigurationKey: host]
        }
        return BackendClient(
            httpClient: httpClient,
            configurationStore: configurationStore,
            tokenSource: tokenSource
        )
    }

    /// 讀取 `shared/backend-contract` 的樣本
    ///
    /// - Parameter name: 樣本的檔名，未來版以 `future/` 開頭
    /// - Returns: 樣本的內容
    /// - Throws: 讀不到檔案時丟出錯誤
    static func contractSample(_ name: String) throws -> Data {
        try Data(contentsOf: TestPaths.backendContract.appending(path: name))
    }
}
