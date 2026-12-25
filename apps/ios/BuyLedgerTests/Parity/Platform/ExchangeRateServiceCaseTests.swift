//
//  ExchangeRateServiceCaseTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import Testing

/// 以現行的 `ExchangeRateService` 比對匯率回應的案例表
struct ExchangeRateServiceCaseTests {

    // spectra-scenario: network-error-handling / A non-success status code is classified as such
    // spectra-scenario: network-error-handling / A malformed payload is classified as a decoding failure
    // spectra-scenario: network-error-handling / Service-reported errors map to their own categories
    // spectra-scenario: network-error-handling / An unrecognized result is classified as a generic service error
    /// 驗證回應原文讀成的匯率表與錯誤回應的分類和案例表相同
    @Test("匯率回應的解析與錯誤分類和案例表相同")
    func fetchLatest_匯率回應案例表_結果和案例表相同() async {
        // Given
        let subject = ExchangeRateCasesParity()

        // When
        let mismatch = await ParityFixtureLibrary.platformCases.mismatch(in: subject)

        // Then
        #expect(mismatch == nil)
    }
}
