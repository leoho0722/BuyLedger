//
//  APIErrorMappingTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/7/29.
//

import Foundation
import Testing

@testable import BuyLedger

/// `ExchangeRateService` 的單元測試，涵蓋服務端錯誤代碼對應至 `APIError` 的結果
struct APIErrorMappingTests {

    /// 驗證 `invalid-key` 與 `inactive-account` 兩種錯誤代碼都轉為無效金鑰錯誤
    ///
    /// - Parameter errorCode: 服務回應中的錯誤代碼
    /// - Throws: `fetchLatest` 沒有丟出任何錯誤，或建立測試 HTTP 回應失敗時由 `#require` 丟出
    @Test(arguments: ["invalid-key", "inactive-account"])
    func fetchLatest_無效憑證或帳號停用_丟出無效金鑰錯誤(errorCode: String) async throws {
        // Given
        let service = try Self.makeService(errorCode: errorCode)
        var actualError: APIError?

        // When
        do {
            _ = try await service.fetchLatest(.usd)
        } catch {
            actualError = error
        }

        // Then
        let error = try #require(actualError)
        let isInvalidKey: Bool
        switch error {
        case .invalidKey:
            isInvalidKey = true

        case .transport, .http, .decoding, .apiError, .quotaExceeded, .permissionDenied,
                .appVerificationFailed:
            isInvalidKey = false
        }
        #expect(isInvalidKey)
    }

    /// 驗證 `quota-reached` 代碼轉為 `.quotaExceeded`
    ///
    /// - Throws: `fetchLatest` 沒有丟出任何錯誤，或建立測試 HTTP 回應失敗時由 `#require` 丟出
    @Test
    func fetchLatest_配額用盡回應_丟出配額錯誤() async throws {
        // Given
        let service = try Self.makeService(errorCode: "quota-reached")
        var actualError: APIError?

        // When
        do {
            _ = try await service.fetchLatest(.usd)
        } catch {
            actualError = error
        }

        // Then
        let error = try #require(actualError)
        let isQuotaExceeded: Bool
        switch error {
        case .quotaExceeded:
            isQuotaExceeded = true

        case .transport, .http, .decoding, .apiError, .invalidKey, .permissionDenied,
                .appVerificationFailed:
            isQuotaExceeded = false
        }
        #expect(isQuotaExceeded)
    }

    /// 驗證未知的服務錯誤代碼 (如 `malformed-request`) 歸為 `.apiError`，並保留原始代碼供上層處理
    ///
    /// - Throws: `fetchLatest` 沒有丟出任何錯誤，或建立測試 HTTP 回應失敗時由 `#require` 丟出
    @Test
    func fetchLatest_其他服務錯誤代碼_保留原始代碼() async throws {
        // Given
        let service = try Self.makeService(errorCode: "malformed-request")
        var actualError: APIError?

        // When
        do {
            _ = try await service.fetchLatest(.usd)
        } catch {
            actualError = error
        }

        // Then
        let error = try #require(actualError)
        let actualCode: String?
        switch error {
        case .apiError(let code):
            actualCode = code

        case .transport, .http, .decoding, .quotaExceeded, .invalidKey, .permissionDenied,
                .appVerificationFailed:
            actualCode = nil
        }
        #expect(actualCode == "malformed-request")
    }
}

// MARK: - Private Method

private extension APIErrorMappingTests {

    /// 建立注入 HTTP 200 服務錯誤回應的 `ExchangeRateService`
    ///
    /// - Parameter errorCode: 服務回應中的錯誤代碼
    /// - Returns: 使用測試 HTTP 回應與 API 金鑰的正式 Service
    /// - Throws: 建立測試 HTTP 回應失敗時丟出錯誤
    static func makeService(errorCode: String) throws -> ExchangeRateService {
        let responseBody = Data(#"{"result":"error","error-type":"\#(errorCode)"}"#.utf8)
        let httpClient = MockHTTPClient()
        httpClient.dataResult = .success(
            try CurrencyMetadataServiceTestSupport.makeHTTPResponse(body: responseBody)
        )
        let configurationStore = CurrencyMetadataServiceTestSupport.makeConfigurationStore(
            apiKey: "network-test-key"
        )
        return ExchangeRateService(
            httpClient: httpClient,
            configurationStore: configurationStore,
            now: { TestEnvironment.fixedNow }
        )
    }
}
