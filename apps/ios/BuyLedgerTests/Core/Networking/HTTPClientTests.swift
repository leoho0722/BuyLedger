//
//  HTTPClientTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/7/29.
//

import Foundation
import Testing

@testable import BuyLedger

/// `HTTPClient` 的單元測試，涵蓋回應的交回與傳輸錯誤的包裝；請求的組成由 `BackendClientTests` 涵蓋
struct HTTPClientTests {

    /// 驗證狀態碼不是 2xx 時也交回內容，由呼叫端決定是不是失敗
    ///
    /// - Throws: 建立測試 URL 失敗或傳輸失敗時丟出錯誤
    @Test
    func data_狀態碼不是二百至二九九_原樣交回內容與狀態碼() async throws {
        // Given
        let url = try #require(URL(string: "https://example.com/unavailable"))
        let body = Data("unavailable".utf8)
        let request = makeRequest(url: url, authorization: "Bearer http-client-status-test")
        MockURLProtocol.setStub(for: request, result: .response(statusCode: 503, body: body))

        // When
        let (receivedBody, response) = try await makeClient().data(for: request)

        // Then
        #expect(receivedBody == body)
        #expect(response.statusCode == 503)
    }

    /// 驗證收到轉址時不送往新的主機，原樣交回要求轉址的回應
    ///
    /// - Throws: 建立測試 URL 失敗，或跟隨轉址而找不到回應時丟出錯誤
    @Test
    func data_收到轉址_不跟隨並交回轉址的回應() async throws {
        // Given
        let url = try #require(URL(string: "https://example.com/moved"))
        let destination = try #require(URL(string: "https://other.example.com/moved"))
        let request = makeRequest(url: url, authorization: "Bearer http-client-redirect-test")
        MockURLProtocol.setStub(for: request, result: .redirect(to: destination))

        // When
        let (_, response) = try await makeClient().data(for: request)

        // Then
        #expect(response.statusCode == 302)
        #expect(response.url == url)
    }

    // spectra-scenario: network-error-handling / A transport failure keeps the framework error
    // spectra-scenario: network-error-handling / A transport failure keeps the framework error / Request times out
    /// 驗證 `URLSession` 回報逾時時，底層錯誤的網域與代碼都保留
    ///
    /// - Throws: 建立測試 URL 失敗、沒有丟出錯誤或沒有底層錯誤時，由 `#require` 丟出
    @Test
    func data_連線逾時_保留系統回報的錯誤() async throws {
        // Given
        let url = try #require(URL(string: "https://example.com/timeout"))
        let request = makeRequest(url: url, authorization: "Bearer http-client-timeout-test")
        MockURLProtocol.setStub(
            for: request,
            result: .failure(domain: NSURLErrorDomain, code: NSURLErrorTimedOut)
        )
        var actualError: APIError?

        // When
        do throws(APIError) {
            _ = try await makeClient().data(for: request)
        } catch {
            actualError = error
        }

        // Then
        let error = try #require(actualError)
        #expect(ParityNetworkFailure(error).kind == .transport)
        let underlying = try #require(error.underlyingError)
        #expect(underlying.domain == NSURLErrorDomain)
        #expect(underlying.code == NSURLErrorTimedOut)
    }
}

// MARK: - Private Method

private extension HTTPClientTests {

    /// 建立由 `MockURLProtocol` 作答的 HTTP client
    ///
    /// - Returns: 不會連線的 `HTTPClient`
    func makeClient() -> HTTPClient {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [MockURLProtocol.self]
        return HTTPClient(session: URLSession(configuration: configuration))
    }

    /// 建立帶授權標頭的請求
    ///
    /// - Parameters:
    ///   - url: 目標網址
    ///   - authorization: 授權標頭，每個測試不同，讓同時執行的測試各自取得自己的回應
    /// - Returns: GET 請求
    func makeRequest(url: URL, authorization: String) -> URLRequest {
        var request = URLRequest(url: url)
        request.setValue(authorization, forHTTPHeaderField: "Authorization")
        return request
    }
}
