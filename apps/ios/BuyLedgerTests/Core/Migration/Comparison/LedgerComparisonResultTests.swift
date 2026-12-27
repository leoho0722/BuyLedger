//
//  LedgerComparisonResultTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedMigration
import Testing

@testable import BuyLedger

/// `LedgerComparisonResult` 依差異決定結果，以及交給共用模組記錄的結果的單元測試
struct LedgerComparisonResultTests {

    /// 每一種差異的組合與預期的結果
    private static let outcomeCases = [
        OutcomeCase(hasDataIssue: false, hasResultIssue: false, expected: .matched),
        OutcomeCase(hasDataIssue: false, hasResultIssue: true, expected: .resultMismatched),
        OutcomeCase(hasDataIssue: true, hasResultIssue: false, expected: .mismatched),
        OutcomeCase(hasDataIssue: true, hasResultIssue: true, expected: .mismatched),
    ]

    /// 驗證資料不同時要重建，只有金額合計或讀取的結果不同時不用；兩種差異都記下
    ///
    /// - Parameter outcomeCase: 差異的組合與預期的結果
    @Test(arguments: LedgerComparisonResultTests.outcomeCases)
    func init_依差異的種類_決定結果(outcomeCase: OutcomeCase) {
        // Given
        let dataIssues = outcomeCase.hasDataIssue
            ? [MigrationIssue(.shadowRecordMismatch, entity: .order, reference: "A1")]
            : []
        let resultIssues = outcomeCase.hasResultIssue
            ? [MigrationIssue(.shadowTotalMismatch, entity: .order, reference: "A1")]
            : []

        // When
        let result = LedgerComparisonResult(
            dataIssues: dataIssues,
            resultIssues: resultIssues,
            legacyChecksum: "checksum"
        )

        // Then
        #expect(result.outcome == outcomeCase.expected)
        #expect(result.issues == dataIssues + resultIssues)
        #expect(result.legacyChecksum == "checksum")
    }

    /// 驗證每一種結果都對應到共用模組的同一種結果
    @Test
    func sharedOutcome_每一種結果_對應共用模組的同一種() {
        // Given
        let outcomes = ComparisonOutcome.allCases

        // When
        let names = outcomes.map(\.sharedOutcome.description)

        // Then
        #expect(names == ["MATCHED", "RESULT_MISMATCHED", "MISMATCHED", "LEGACY_STORE_EMPTY"])
    }
}

// MARK: - Nested Types

extension LedgerComparisonResultTests {

    /// 差異的組合與預期的結果
    struct OutcomeCase: Sendable {

        /// 是否有資料的差異
        let hasDataIssue: Bool

        /// 是否有金額合計或讀取結果的差異
        let hasResultIssue: Bool

        /// 預期的結果
        let expected: ComparisonOutcome
    }
}
