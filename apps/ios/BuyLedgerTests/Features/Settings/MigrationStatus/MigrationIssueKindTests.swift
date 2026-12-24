//
//  MigrationIssueKindTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/24.
//

import BuyLedgerShared
import Foundation
import Testing

@testable import BuyLedger

/// `MigrationIssueKind` 的單元測試
struct MigrationIssueKindTests {

    // spectra-scenario: migration-diagnostics / A duplicate order identifier issue
    /// 驗證匯入前的掃描會記錄的每一種問題都有對應的說明
    ///
    /// - Parameter code: 掃描記錄的代碼
    @Test(arguments: LegacyLedgerFinding.Code.allCases)
    func init_匯入前掃描的代碼_都有說明(code: LegacyLedgerFinding.Code) {
        // Given
        let rawValue = code.rawValue

        // When
        let kind = MigrationIssueKind(rawValue: rawValue)

        // Then
        #expect(kind != nil)
    }

    /// 驗證共用模組自己會記錄的每一種問題都有對應的說明
    ///
    /// - Parameter code: 共用模組記錄的代碼
    @Test(arguments: sharedFindingCodes())
    func init_共用模組記錄的代碼_都有說明(code: String) {
        // Given
        let rawValue = code

        // When
        let kind = MigrationIssueKind(rawValue: rawValue)

        // Then
        #expect(kind != nil)
    }

    /// 驗證 App 在匯入之外記錄的每一種問題都有對應的說明
    ///
    /// - Parameter code: App 記錄的代碼
    @Test(arguments: MigrationFindingCode.allCases)
    func init_App記錄的代碼_都有說明(code: MigrationFindingCode) {
        // Given
        let rawValue = code.rawValue

        // When
        let kind = MigrationIssueKind(rawValue: rawValue)

        // Then
        #expect(kind != nil)
    }

    /// 驗證每一種問題的說明都不相同
    @Test
    func title_全部的種類_說明各自不同() {
        // Given
        let kinds = MigrationIssueKind.allCases

        // When
        let titles = Set(kinds.map(\.title.key))

        // Then
        #expect(titles.count == kinds.count)
    }
}
