//
//  ComparisonOutcomeTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/24.
//

import Testing

@testable import BuyLedger

/// `ComparisonOutcome` 依疑點與兩邊是否相同決定結果的單元測試
struct ComparisonOutcomeTests {

    /// 每一種疑點與兩邊是否相同的組合
    private static let outcomeCases = [
        OutcomeCase(isDataEqual: true, areResultsEqual: true, expected: .matched),
        OutcomeCase(isDataEqual: true, areResultsEqual: false, expected: .resultMismatched),
        OutcomeCase(isDataEqual: false, areResultsEqual: true, expected: .mismatched),
        OutcomeCase(
            suspicion: .lostWrites,
            isDataEqual: true,
            areResultsEqual: true,
            expected: .matched
        ),
        OutcomeCase(
            suspicion: .lostWrites,
            isDataEqual: true,
            areResultsEqual: false,
            expected: .resultMismatched
        ),
        OutcomeCase(
            suspicion: .lostWrites,
            isDataEqual: false,
            areResultsEqual: true,
            expected: .queueLost
        ),
        OutcomeCase(
            suspicion: .difference,
            isDataEqual: true,
            areResultsEqual: true,
            expected: .resultMismatched
        ),
        OutcomeCase(
            suspicion: .difference,
            isDataEqual: false,
            areResultsEqual: true,
            expected: .mismatched
        ),
    ]

    /// 驗證資料不同時依疑點分成不符與佇列遺失，資料相同時只有結果不同過才算不符
    ///
    /// - Parameter outcomeCase: 疑點、兩邊是否相同與預期的結果
    @Test(arguments: ComparisonOutcomeTests.outcomeCases)
    func init_疑點與兩邊是否相同_決定結果(outcomeCase: OutcomeCase) {
        // Given
        let suspicion = outcomeCase.suspicion

        // When
        let outcome = ComparisonOutcome(
            suspicion: suspicion,
            isDataEqual: outcomeCase.isDataEqual,
            areResultsEqual: outcomeCase.areResultsEqual
        )

        // Then
        #expect(outcome == outcomeCase.expected)
    }

    /// 驗證每一種結果交給共用模組記錄後再讀出仍然相同
    ///
    /// - Parameter outcome: 比對的結果
    @Test(arguments: ComparisonOutcome.allCases)
    func sharedOutcome_每一種結果_轉換後再讀出相同(outcome: ComparisonOutcome) {
        // Given
        let sharedOutcome = outcome.sharedOutcome

        // When
        let convertedOutcome = ComparisonOutcome(sharedOutcome)

        // Then
        #expect(convertedOutcome == outcome)
    }
}

// MARK: - Nested Types

extension ComparisonOutcomeTests {

    /// 比對之前的疑點、兩邊是否相同與預期的結果
    struct OutcomeCase: Sendable {

        /// 比對之前兩邊可能不同的原因
        var suspicion: MirrorSequenceTracker.Suspicion?

        /// 每一筆紀錄與照片是否都相同
        let isDataEqual: Bool

        /// 金額合計與讀取的結果是否都相同
        let areResultsEqual: Bool

        /// 預期的結果
        let expected: ComparisonOutcome
    }
}
