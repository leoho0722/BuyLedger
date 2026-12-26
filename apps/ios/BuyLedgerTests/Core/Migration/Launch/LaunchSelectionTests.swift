//
//  LaunchSelectionTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import Testing

@testable import BuyLedger

/// `LaunchSelection` 的單元測試，涵蓋交給共用模組的代碼，以及要不要確認與解鎖
struct LaunchSelectionTests {

    /// 驗證每件事都有自己的代碼，由代碼還原成同一件事，並帶著要不要確認與解鎖
    ///
    /// - Parameter example: 使用者選的事與預期的內容
    @Test("每件事的代碼、確認與解鎖條件固定", arguments: Example.allCases)
    func code_每一件事_還原成同一件事並帶著條件(example: Example) {
        // When
        let selection = LaunchSelection(code: example.code)

        // Then
        #expect(selection == example.selection)
        #expect(example.selection.code == example.code)
        #expect(example.selection.needsConfirmation == example.needsConfirmation)
        #expect(example.selection.needsUnlock == example.needsUnlock)
    }

    /// 驗證列出的例子涵蓋每一種動作，新增動作時要補上它的條件
    @Test("例子涵蓋每一種動作")
    func allCases_每一種動作_都有例子() {
        // When
        let resolutions = Example.allCases.compactMap { example -> LaunchResolution? in
            guard case .resolution(let resolution) = example.selection else {
                return nil
            }
            return resolution
        }

        // Then
        #expect(Set(resolutions) == Set(LaunchResolution.allCases))
    }

    /// 驗證不認得的代碼沒有結果
    ///
    /// - Parameter code: 不認得的代碼
    @Test("不認得的代碼沒有結果", arguments: ["", "Retry", "unknown"])
    func init_不認得的代碼_沒有結果(code: String) {
        // When
        let selection = LaunchSelection(code: code)

        // Then
        #expect(selection == nil)
    }
}

// MARK: - Nested Types

extension LaunchSelectionTests {

    /// 使用者可以選的一件事
    enum Example: CaseIterable, Sendable {

        /// 再試一次
        case retry

        /// 以 SwiftData 現有的資料繼續
        case continueWithLegacyStore

        /// 復原打不開的 SwiftData
        case recoverLegacyStore

        /// 以共用資料庫填回 SwiftData
        case restoreFromSharedStore

        /// 維持沒有訂單
        case continueEmpty

        /// 復原失敗後回到阻擋畫面
        case cancelRecovery

        /// 對應的值
        var selection: LaunchSelection {
            switch self {
            case .retry:
                .resolution(.retry)

            case .continueWithLegacyStore:
                .resolution(.continueWithLegacyStore)

            case .recoverLegacyStore:
                .resolution(.recoverLegacyStore)

            case .restoreFromSharedStore:
                .resolution(.restoreFromSharedStore)

            case .continueEmpty:
                .resolution(.continueEmpty)

            case .cancelRecovery:
                .recoveryCancellation
            }
        }

        /// 預期的代碼
        var code: String {
            switch self {
            case .retry:
                "retry"

            case .continueWithLegacyStore:
                "continueWithLegacyStore"

            case .recoverLegacyStore:
                "recoverLegacyStore"

            case .restoreFromSharedStore:
                "restoreFromSharedStore"

            case .continueEmpty:
                "continueEmpty"

            case .cancelRecovery:
                "cancelRecovery"
            }
        }

        /// 預期要不要再確認一次
        var needsConfirmation: Bool {
            switch self {
            case .continueWithLegacyStore, .recoverLegacyStore, .continueEmpty:
                true

            case .retry, .restoreFromSharedStore, .cancelRecovery:
                false
            }
        }

        /// 預期要不要先解鎖
        var needsUnlock: Bool {
            switch self {
            case .continueWithLegacyStore, .restoreFromSharedStore, .continueEmpty:
                true

            case .retry, .recoverLegacyStore, .cancelRecovery:
                false
            }
        }
    }
}
