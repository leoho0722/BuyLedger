//
//  SharedExchangeRateProviderCaseTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import Testing

/// 以交給共用程式碼的 `SharedExchangeRateProvider` 比對匯率回應的案例表
struct SharedExchangeRateProviderCaseTests {

    // spectra-scenario: network-error-handling / A non-success status code is classified as such
    // spectra-scenario: network-error-handling / A malformed payload is classified as a decoding failure
    // spectra-scenario: network-error-handling / An answer without the backend's error format
    // spectra-scenario: backend-client-access / A rate keeps its exact value
    // spectra-scenario: backend-client-access / A rate keeps its exact value / rate text
    // spectra-scenario: backend-client-access / The response names no provider
    // spectra-scenario: shared-presentation-store / A wrong conversion into the shared categories
    /// 驗證共用程式碼收到的匯率表與失敗類別和案例表相同
    @Test("匯率表與失敗的分類和案例表相同")
    func fetchLatest_匯率回應案例表_結果和案例表相同() async {
        // Given
        let subject = ExchangeRateCasesParity()

        // When
        let mismatch = await ParityFixtureLibrary(sharedDirectory: "platform")
            .mismatch(in: subject)

        // Then
        #expect(mismatch == nil)
    }
}
