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

    /// 驗證補充說明只顯示欄位與操作的名稱，checksum、結果代碼與備份名稱都不顯示
    ///
    /// - Parameters:
    ///   - kind: 問題的種類
    ///   - detail: 共用資料庫實際記錄的補充說明
    ///   - expected: 預期顯示的文字
    @Test(
        arguments: [
            (.unknownEnumValue, "receiptStatus", "receiptStatus"),
            (
                .shadowResultMismatch,
                "mergeOrders source=succeeded shared=saveFailed fields=profit,notes",
                "mergeOrders · profit, notes"
            ),
            (
                .shadowResultMismatch,
                "saveOrder source=succeeded shared=databaseUnavailable fields=",
                "saveOrder"
            ),
            (
                .shadowReadMismatch,
                "fetchOrders source=succeeded shared=succeeded fields=",
                "fetchOrders"
            ),
            (.shadowReadMismatch, "fetchCatalog", "fetchCatalog"),
            (.shadowResultUnknown, "saveOrder", "saveOrder"),
            (.shadowRecordMismatch, "chargedAmount, photos", "chargedAmount, photos"),
            (.shadowRecordMismatch, "missingInShared", ""),
            (.shadowRecordMismatch, "missingInSource", ""),
            (.shadowTotalMismatch, "profit", "profit"),
            (.formulaMismatch, "profit, monthlyRevenue", "profit, monthlyRevenue"),
            (
                .formulaMismatch,
                "profit, feeLines#1.missingInShared, margin.missingInApp",
                "profit, feeLines#1, margin"
            ),
            (
                .formulaMismatch,
                "unconvertible.unreadableValue.feeEntries.rounding",
                "feeEntries.rounding"
            ),
            (.formulaMismatch, "unconvertible.unstorableValue", ""),
            (.formulaMismatch, "sharedFailed.dataCorruption", ""),
            (.checksumMismatch, "039058c6 787c798e", ""),
            (.writeFailed, "insertAll diskFull", ""),
            (.legacyStoreEmpty, "source=0 shared=12", ""),
            (.legacyStoreBehind, "writeBackBehind", ""),
            (.alignmentRemoved, "landing-20261225T093015123Z", ""),
            (.photoFileRestored, "039058c6", ""),
            (.photoFileMissing, "039058c6", ""),
        ] as [(MigrationIssueKind, String, String)]
    )
    func names_各種問題_只有欄位與操作名稱(
        kind: MigrationIssueKind,
        detail: String,
        expected: String
    ) {
        // When
        let names = kind.names(in: detail)

        // Then
        #expect(names == expected)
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
