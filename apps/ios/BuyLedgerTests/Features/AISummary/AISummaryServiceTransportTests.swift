//
//  AISummaryServiceTransportTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/9/27.
//

import Foundation
import Testing

@testable import BuyLedger

/// `AISummaryService` 的單元測試，以 `MockChatURLProtocol` 注入傳輸失敗與轉址
struct AISummaryServiceTransportTests {

    // MARK: - Properties

    /// 受測服務的建立方式
    private let support = AISummaryServiceTestSupport()

    /// 驗證供應商要求轉址時，憑證與摘要內容不送往新的主機，串流以錯誤結束
    ///
    /// - Throws: 建立測試 URL 失敗或沒有收到請求時，由 `#require` 丟出
    @Test
    func streamSummary_收到轉址_不送往新的主機() async throws {
        // Given
        let token = "summary-redirect"
        let destination = try #require(URL(string: "https://other.example.com/v1/messages"))
        MockChatURLProtocol.setRedirectStub(credential: token, to: destination)
        let service = support.makeService()
        var actualError: (any Error)?

        // When
        do {
            for try await _ in service.streamSummary(
                "prompt",
                .anthropic,
                "model",
                .accessToken(token)
            ) {}
        } catch {
            actualError = error
        }

        // Then
        let request = try #require(MockChatURLProtocol.lastRequest(credential: token))
        #expect(request.url?.host() == "api.anthropic.com")
        #expect(actualError is APIError)
    }

    /// 驗證 `streamSummary` 在收到回應前遇到傳輸失敗時，錯誤包成 `.transport`，底層 `NSError` 的網域與代碼與注入的失敗相同
    ///
    /// - Throws: 預期的 Service 錯誤未出現時由 `#require` 丟出測試失敗
    @Test
    func streamSummary_回應前傳輸失敗_包成傳輸錯誤並保留底層網域與代碼() async throws {
        // Given
        let token = "summary-transport-error"
        MockChatURLProtocol.setStub(
            credential: token,
            failure: .init(domain: NSURLErrorDomain, code: -1009)
        )
        let service = support.makeService()
        var actualError: (any Error)?

        // When
        do {
            for try await _ in service.streamSummary(
                "prompt",
                .anthropic,
                "model",
                .accessToken(token)
            ) {}
        } catch {
            actualError = error
        }

        // Then
        let error = try #require(actualError as? APIError)
        let underlyingError: (any Error & Sendable)?
        switch error {
        case .transport(let underlying):
            underlyingError = underlying

        case .http, .decoding, .apiError, .quotaExceeded, .invalidKey, .permissionDenied,
                .appVerificationFailed:
            underlyingError = nil
        }
        let underlying = try #require(underlyingError)
        let actualUnderlying = underlying as NSError
        #expect(actualUnderlying.domain == NSURLErrorDomain)
        #expect(actualUnderlying.code == -1009)
    }
}
