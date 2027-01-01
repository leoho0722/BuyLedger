//
//  AISummaryProviderCatalogTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import Testing

/// 以現行的 `AISummaryProvider` 比對供應商目錄的案例表，共用模組的目錄比對同一份檔案
struct AISummaryProviderCatalogTests {

    // spectra-scenario: ai-order-summary / The default configuration summarizes with Claude Sonnet 5.6
    /// 驗證預設供應商、供應商代碼與預設模型和案例表相同
    @Test("供應商目錄和案例表相同")
    func allCases_供應商目錄案例表_和案例表相同() async {
        // Given
        let subject = AISummaryProviderCatalogParity()

        // When
        let mismatch = await ParityFixtureLibrary(sharedDirectory: "platform")
            .mismatch(in: subject)

        // Then
        #expect(mismatch == nil)
    }
}
