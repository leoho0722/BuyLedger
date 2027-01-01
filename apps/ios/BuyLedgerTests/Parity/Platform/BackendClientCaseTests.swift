//
//  BackendClientCaseTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/26.
//

import Testing

/// 以 `BackendClient` 比對後端請求的案例表
struct BackendClientCaseTests {

    // spectra-scenario: backend-client-access / The backend rejects an old token
    // spectra-scenario: backend-client-access / App Check provides no token
    // spectra-scenario: backend-client-access / The device is offline
    // spectra-scenario: backend-client-access / The client of one platform treats an answer differently
    // spectra-scenario: backend-client-access / The client of one platform treats an answer differently / attempts and results
    // spectra-scenario: network-error-handling / A non-success status code is classified as such
    // spectra-scenario: network-error-handling / An answer without the backend's error format
    // spectra-scenario: network-error-handling / A malformed payload is classified as a decoding failure
    // spectra-scenario: network-error-handling / The app cannot be verified
    // spectra-scenario: network-error-handling / A failure reaches the caller unretried
    // spectra-scenario: network-error-handling / A platform implementation raises an unexpected error / error classification
    /// 驗證送出的次數、要求的 token 與失敗的分類和案例表相同
    @Test("後端請求的重試與錯誤分類和案例表相同")
    func value_後端請求案例表_結果和案例表相同() async {
        // Given
        let subject = BackendClientCasesParity()

        // When
        let mismatch = await ParityFixtureLibrary(sharedDirectory: "platform")
            .mismatch(in: subject)

        // Then
        #expect(mismatch == nil)
    }
}
