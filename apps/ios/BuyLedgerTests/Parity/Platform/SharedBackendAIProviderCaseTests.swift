//
//  SharedBackendAIProviderCaseTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/26.
//

import Testing

/// 以交給共用程式碼的 `SharedBackendAIProvider` 比對 AI 憑證與模型選單的案例表
struct SharedBackendAIProviderCaseTests {

    // spectra-scenario: network-error-handling / A non-success status code is classified as such
    // spectra-scenario: network-error-handling / A malformed payload is classified as a decoding failure
    // spectra-scenario: network-error-handling / An answer without the backend's error format
    /// 驗證共用程式碼收到的憑證、選單與失敗類別和案例表相同
    @Test("AI 憑證、模型選單與失敗的分類和案例表相同")
    func issueCredentialAndFetchModelMenu_後端回應案例表_結果和案例表相同() async {
        // Given
        let subject = BackendAIServiceCasesParity()

        // When
        let mismatch = await ParityFixtureLibrary(sharedDirectory: "platform")
            .mismatch(in: subject)

        // Then
        #expect(mismatch == nil)
    }
}
