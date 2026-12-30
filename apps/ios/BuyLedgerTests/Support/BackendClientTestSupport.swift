//
//  BackendClientTestSupport.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/26.
//

import Foundation
import Testing

@testable import BuyLedger

/// 建立連到假主機的 `BackendClient` 與 HTTP 回應的替身，並讀取 App 與後端共用的回應樣本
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

    /// 建立 HTTP client 測試使用的回應
    ///
    /// - Parameters:
    ///   - body: HTTP 回應內容
    ///   - statusCode: HTTP 狀態碼，預設為成功
    /// - Returns: 回應內容與指定的 HTTP 狀態
    /// - Throws: 固定 URL 或 `HTTPURLResponse` 無法建立時由 `#require` 丟出測試斷言錯誤
    static func makeHTTPResponse(
        body: Data,
        statusCode: Int = 200
    ) throws -> (Data, HTTPURLResponse) {
        let url = try #require(URL(string: "https://example.com/resource"))
        let response = try #require(
            HTTPURLResponse(
                url: url,
                statusCode: statusCode,
                httpVersion: nil,
                headerFields: nil
            )
        )
        return (body, response)
    }

    /// 建立依案例表的回應作答的 HTTP client
    ///
    /// - Parameter response: 要回傳的回應；`nil` 代表傳輸失敗
    /// - Returns: 已設定回應的 HTTP client
    /// - Throws: 回應無法建立時由 `#require` 丟出測試斷言錯誤
    static func makeHTTPClient(
        respondingWith response: ParityHTTPResponse?
    ) throws -> MockHTTPClient {
        let httpClient = MockHTTPClient()
        if let response {
            httpClient.dataResult = .success(
                try Self.makeHTTPResponse(
                    body: Data(response.body.utf8),
                    statusCode: response.statusCode
                )
            )
        }
        return httpClient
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
