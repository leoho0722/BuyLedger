//
//  AISummaryCredentialTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/27.
//

import Testing

@testable import BuyLedger

/// `AISummaryCredential` 的單元測試
struct AISummaryCredentialTests {

    /// 驗證印出憑證時只看得到種類，看不到內容
    ///
    /// - Parameters:
    ///   - credential: 要印出的憑證
    ///   - expected: 預期的文字
    @Test(
        "印出憑證時看不到內容",
        arguments: [
            (.accessToken("fake-credential"), "accessToken(***)"),
            (.apiKey("fake-credential"), "apiKey(***)"),
        ] as [(AISummaryCredential, String)]
    )
    func description_印出憑證_看不到內容(credential: AISummaryCredential, expected: String) {
        // Given
        var dumped = ""

        // When
        let described = String(describing: credential)
        let reflected = String(reflecting: credential)
        dump(credential, to: &dumped)

        // Then
        #expect(described == expected)
        #expect(reflected == expected)
        #expect(!dumped.contains("fake-credential"))
    }
}
