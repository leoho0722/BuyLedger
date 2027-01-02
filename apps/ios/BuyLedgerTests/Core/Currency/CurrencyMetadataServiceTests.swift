//
//  CurrencyMetadataServiceTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/9/26.
//

import Foundation
import Testing

@testable import BuyLedger

/// `CurrencyMetadataService` 的單元測試，涵蓋契約樣本的解碼與請求的對象，使用真的共用資料庫；錯誤分類由案例表涵蓋
struct CurrencyMetadataServiceTests {

    // MARK: - Properties

    /// 受測幣別清單服務的建立方式
    private let support = CurrencyMetadataServiceTestSupport()

    /// 測試共用的固定時間與曆法
    private let testEnvironment = TestEnvironment()

    // spectra-scenario: backend-client-access / Observing the network traffic
    /// 驗證只送出一個請求，對象是後端，不是匯率供應商
    ///
    /// - Throws: 建立共用資料庫、讀取契約的樣本或刷新失敗時丟出錯誤
    @Test
    func refreshIfStale_沒有快取_只向後端送出一個請求() async throws {
        try await SharedTestLedger().withEnvironment { environment in
            // Given
            let httpClient = try makeHTTPClient(sample: "currencies.json")
            let service = support.makeService(
                environment: environment,
                httpClient: httpClient,
                now: testEnvironment.fixedNow
            )

            // When
            _ = try await service.refreshIfStale(0)

            // Then
            #expect(
                httpClient.dataReceivedArguments.map { $0.url?.absoluteString }
                    == ["https://backend.example.invalid/v1/currencies"]
            )
        }
    }

    // spectra-scenario: backend-client-access / The backend adds fields and a provider
    // spectra-scenario: backend-client-access / The published contract changes
    /// 驗證契約的樣本和多了不認得欄位的未來版讀出相同的清單，更新時間是 App 取得清單的時間
    ///
    /// - Parameter sample: 樣本的檔名
    /// - Throws: 建立共用資料庫、讀取契約的樣本或刷新失敗時丟出錯誤
    @Test(arguments: ["currencies.json", "future/currencies.json"])
    func refreshIfStale_契約樣本與未來版_存下相同的清單(sample: String) async throws {
        try await SharedTestLedger().withEnvironment { environment in
            // Given
            let service = support.makeService(
                environment: environment,
                httpClient: try makeHTTPClient(sample: sample),
                now: testEnvironment.fixedNow
            )

            // When
            let isRefreshed = try await service.refreshIfStale(0)

            // Then
            let content = try await SharedCurrencyCache(environment: environment).fetch()
            #expect(isRefreshed)
            #expect(try await service.fetchCodes() == [
                CurrencyCode(rawValue: "AED"), .jpy, .twd, .usd,
            ])
            #expect(content.updatedAt == testEnvironment.fixedNow)
        }
    }
}

// MARK: - Private Method

private extension CurrencyMetadataServiceTests {

    /// 建立以契約樣本作答的 HTTP client
    ///
    /// - Parameter sample: 樣本的檔名
    /// - Returns: 已設定回應的 HTTP client
    /// - Throws: 讀不到樣本或無法建立回應時丟出錯誤
    func makeHTTPClient(sample: String) throws -> MockHTTPClient {
        let httpClient = MockHTTPClient()
        httpClient.dataResult = .success(
            try BackendClientTestSupport().makeHTTPResponse(
                body: BackendContractSampleReader().read(sample)
            )
        )
        return httpClient
    }
}
