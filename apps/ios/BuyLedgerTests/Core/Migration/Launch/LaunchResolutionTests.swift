//
//  LaunchResolutionTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import Testing

@testable import BuyLedger

/// `LaunchResolution` 的單元測試，涵蓋交給共用模組的代碼，以及要不要確認與解鎖
struct LaunchResolutionTests {

    /// 驗證每種動作有固定的代碼，由代碼還原成同一種動作，並帶著要不要確認與解鎖
    ///
    /// - Parameter resolution: 使用者可以選擇的動作
    @Test("每種動作的代碼、確認與解鎖條件固定", arguments: LaunchResolution.allCases)
    func rawValue_每一種動作_還原成同一種動作並帶著條件(resolution: LaunchResolution) {
        // Given
        let expected = resolution.expectation

        // When
        let restored = LaunchResolution(rawValue: expected.code)

        // Then
        #expect(restored == resolution)
        #expect(resolution.needsConfirmation == expected.needsConfirmation)
        #expect(resolution.needsUnlock == expected.needsUnlock)
    }
}

// MARK: - Computed Properties

private extension LaunchResolution {

    /// 預期的代碼、要不要再確認一次，以及要不要先解鎖
    var expectation: (code: String, needsConfirmation: Bool, needsUnlock: Bool) {
        switch self {
        case .retry:
            ("retry", false, false)

        case .continueWithLocalData:
            ("continueWithLocalData", true, true)

        case .moveSharedLedgerAside:
            ("moveSharedLedgerAside", true, true)

        case .recoverLegacyStore:
            ("recoverLegacyStore", true, true)

        case .restoreFromSharedLedger:
            ("restoreFromSharedStore", false, true)

        case .startEmpty:
            ("startEmpty", true, true)

        case .importRetiredStore:
            ("importRetiredStore", true, true)
        }
    }
}
