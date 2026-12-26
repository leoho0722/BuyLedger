//
//  CurrencyMetadataServiceTestSupport.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/9/26.
//

import BuyLedgerShared
import Foundation
import Testing

@testable import BuyLedger

/// 提供幣別與網路測試共用的 HTTP 回應與幣別主檔 Service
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

    /// 以共用資料庫的快取建立正式幣別主檔 Service
    ///
    /// - Parameters:
    ///   - environment: 存放快取的共用物件
    ///   - httpClient: 替後端作答的 HTTP client
    ///   - now: 測試使用的固定時間
    /// - Returns: 使用測試替身的正式 Service
    static func makeService(
        environment: KotlinReference<SharedEnvironment>,
        httpClient: MockHTTPClient,
        now: Date
    ) -> CurrencyMetadataService {
        CurrencyMetadataService(
            cache: SharedCurrencyCache(environment: environment),
            backend: BackendClientTestSupport.makeClient(httpClient: httpClient),
            now: { now }
        )
    }
}
