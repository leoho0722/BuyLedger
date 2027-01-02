//
//  SharedCurrencyCatalogProviderCaseTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import Testing

/// 以交給共用程式碼的 `SharedCurrencyCatalogProvider` 比對幣別清單快取的案例表
struct SharedCurrencyCatalogProviderCaseTests {

    // spectra-scenario: currency-metadata-cache / An empty result preserves the existing cache
    // spectra-scenario: currency-metadata-cache / A non-empty result replaces the cache
    // spectra-scenario: currency-metadata-cache / A failed refresh preserves the existing cache
    /// 驗證快取是否過期、刷新結果、失敗時保留的快取與請求次數和案例表相同
    @Test("幣別清單的快取結果和案例表相同")
    func refreshIfStale_幣別清單案例表_結果和案例表相同() async {
        // Given
        let subject = CurrencyCatalogCasesParity()

        // When
        let mismatch = await ParityFixtureLibrary(sharedDirectory: "platform")
            .mismatch(in: subject)

        // Then
        #expect(mismatch == nil)
    }
}
