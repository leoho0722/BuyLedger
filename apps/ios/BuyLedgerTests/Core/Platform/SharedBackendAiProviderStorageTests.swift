//
//  SharedBackendAiProviderStorageTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/26.
//

import BuyLedgerSharedCapabilities
import Testing

@testable import BuyLedger

/// 確認後端發放的憑證沒有留在裝置上
@Suite(.timeLimit(.minutes(1)))
struct SharedBackendAiProviderStorageTests {

    // spectra-scenario: api-key-handling / Searching the device for the credential
    /// 驗證取得憑證並用它產生摘要之後，Keychain、UserDefaults 與 App 容器都找不到憑證
    ///
    /// - Throws: 取得憑證、產生摘要或搜尋失敗時丟出錯誤
    @Test("產生摘要之後，裝置上找不到憑證")
    func issueCredential_產生摘要之後_裝置上找不到憑證() async throws {
        // Given
        let credential = "fake-issued-credential-for-storage-search"
        let client = BackendClient.issuing(credential)
        let provider = SharedBackendAiProvider(makeClient: { client })
        let generator = SharedAiSummaryGenerator { AISummaryServiceTestSupport.makeService() }
        let emitter = RecordingAiSummaryEmitter()
        MockChatURLProtocol.setStub(
            apiKey: credential,
            statusCode: 200,
            body: AISummaryServiceTestSupport.makeSSEBody(
                AISummaryServiceTestSupport.makeSuccessEvents(texts: ["本週共 3 筆"])
            )
        )

        // When
        let result = try await provider.issueCredential(providerId: "anthropic")
        guard case .issued(let issued) = result.sealedType() else {
            Issue.record("沒有取得憑證")
            return
        }
        _ = try await generator.generate(
            request: SharedCapabilities.AiSummaryRequest(
                prompt: "整理訂單",
                providerId: "anthropic",
                model: "example-model",
                apiKey: issued.value.credential.secret
            ),
            emitter: emitter
        )
        let locations = try StoredContentSearch(text: credential).locations()

        // Then
        #expect(emitter.received == ["本週共 3 筆"])
        #expect(locations.isEmpty)
    }
}
