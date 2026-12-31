//
//  SharedAiSummaryGeneratorCaseTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/27.
//

import Testing

/// 以交給共用程式碼的 `SharedAiSummaryGenerator` 比對 AI 摘要的案例表
struct SharedAiSummaryGeneratorCaseTests {

    // spectra-scenario: network-error-handling / Failures of the AI provider keep their categories
    // spectra-scenario: shared-presentation-store / Both platforms classify an answer of the AI provider
    // spectra-scenario: ai-order-summary / Service or transport error / chat client failure mapping
    /// 驗證共用程式碼收到的片段與失敗類別和案例表相同
    @Test("AI 供應商的回應交出的片段與失敗的分類和案例表相同")
    func generate_供應商回應案例表_結果和案例表相同() async {
        // Given
        let subject = AiSummaryFailureCasesParity()

        // When
        let mismatch = await ParityFixtureLibrary(sharedDirectory: "platform")
            .mismatch(in: subject)

        // Then
        #expect(mismatch == nil)
    }
}
