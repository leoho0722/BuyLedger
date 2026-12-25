//
//  CurrencyMetadataServiceTestSupport.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/9/26.
//

import BuyLedgerShared
import ComposableArchitecture
import Foundation
import Testing

@testable import BuyLedger

/// 提供幣別與網路測試共用的設定來源、HTTP 回應與幣別主檔 Service
enum CurrencyMetadataServiceTestSupport {}

// MARK: - Internal Method

extension CurrencyMetadataServiceTestSupport {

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

    /// 以指定依賴與 API key 字串建立正式幣別主檔 Service，設定來源由 API key 自動包裝
    ///
    /// - Parameters:
    ///   - environment: 存放快取的共用物件
    ///   - httpClient: 要注入的 HTTP client
    ///   - apiKey: 要提供給 Service 的 API key
    ///   - now: 測試使用的固定時間
    /// - Returns: 已注入測試依賴的正式 Service
    static func makeService(
        environment: KotlinReference<SharedEnvironment>,
        httpClient: MockHTTPClient,
        apiKey: String?,
        now: Date
    ) -> CurrencyMetadataService {
        Self.makeService(
            environment: environment,
            httpClient: httpClient,
            configurationStore: Self.makeConfigurationStore(apiKey: apiKey),
            now: now
        )
    }

    /// 以指定依賴與現成的設定來源建立正式幣別主檔 Service，供測試檢查設定來源的讀取紀錄
    ///
    /// - Parameters:
    ///   - environment: 存放快取的共用物件
    ///   - httpClient: 要注入的 HTTP client
    ///   - configurationStore: 要注入的設定來源
    ///   - now: 測試使用的固定時間
    /// - Returns: 已注入測試依賴的正式 Service
    static func makeService(
        environment: KotlinReference<SharedEnvironment>,
        httpClient: MockHTTPClient,
        configurationStore: MockAppConfigurationStore,
        now: Date
    ) -> CurrencyMetadataService {
        withDependencies {
            $0.sharedEnvironment = environment
            $0.httpClient = httpClient
            $0.appConfigurationStore = configurationStore
            $0.date = .constant(now)
        } operation: {
            CurrencyMetadataService.liveValue
        }
    }

    /// 建立回傳指定 API key 的設定來源
    ///
    /// - Parameter apiKey: 要回傳的 API key，`nil` 代表未設定
    /// - Returns: 可記錄讀取 `key` 的設定來源
    static func makeConfigurationStore(apiKey: String?) -> MockAppConfigurationStore {
        let configurationStore = MockAppConfigurationStore()
        if let apiKey {
            configurationStore.stringResult = [
                ExchangeRateEndpoint.apiKeyConfigurationKey: apiKey,
            ]
        }
        return configurationStore
    }
}
