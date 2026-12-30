//
//  PersistenceRecoveryErrorTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/30.
//

import Foundation
import Testing

@testable import BuyLedger

/// `PersistenceRecoveryError` 的單元測試，涵蓋復原錯誤說明
struct PersistenceRecoveryErrorTests {

    // spectra-scenario: persistence-error-contract / The failure screen still shows a readable reason
    /// 驗證 `.directoryCreationFailed` 含底層錯誤時，`errorDescription` 保留底層說明
    ///
    /// - Note: 底層說明為「Recovery directory is unavailable.」
    @Test
    func errorDescription_復原錯誤包含底層原因_回傳底層本地化說明() {
        // Given
        let sourceError = NSError(
            domain: "com.leoho.BuyLedger.recovery-test",
            code: 2,
            userInfo: [NSLocalizedDescriptionKey: "Recovery directory is unavailable."]
        )
        let error = PersistenceRecoveryError.directoryCreationFailed(underlying: sourceError)

        // When
        let actualDescription = error.errorDescription

        // Then
        #expect(actualDescription == "Recovery directory is unavailable.")
    }
}
