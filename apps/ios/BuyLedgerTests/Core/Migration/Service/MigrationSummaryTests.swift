//
//  MigrationSummaryTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/24.
//

import Testing

@testable import BuyLedger

/// `MigrationSummary` 的單元測試
struct MigrationSummaryTests {

    // MARK: - Properties

    /// 每一種工作的摘要與遙測分組的名稱
    private static let summaries: [(MigrationSummary, String)] = [
        (
            .imported(
                MigrationImportSummary(
                    result: LegacyImportResult(
                        outcome: .completed,
                        recordCounts: [:],
                        findings: []
                    ),
                    duration: 1,
                    appVersion: "2.7.0 (1)"
                )
            ),
            "LegacyImport.completed"
        ),
        (
            .compared(
                MigrationComparisonSummary(
                    result: LedgerComparisonResult(outcome: .queueLost, issues: []),
                    recordCounts: [:],
                    status: nil,
                    at: MigrationTestDevice.launchTime
                )
            ),
            "ShadowComparison.queueLost"
        ),
        (
            .landed(
                MigrationLandingSummary(
                    reason: .landingFailed(.notEqual, attemptCount: 1),
                    counts: ReverseAlignment.Counts(),
                    duration: 1
                )
            ),
            "Landing.notEqual"
        ),
        (
            .switched(MigrationSwitchSummary(failure: .notEqual, recordCounts: [:], duration: 1)),
            "PrimarySwitch.notEqual"
        ),
        (makeAlignmentSummary(counts: nil, failure: nil), "PrimaryComparison.mismatched"),
        (makeAlignmentSummary(counts: .init(), failure: nil), "PrimaryComparison.aligned"),
        (makeAlignmentSummary(counts: .init(), failure: .notEqual), "PrimaryComparison.notEqual"),
    ]

    /// 驗證不同的工作與結果各自分組，內容取自各自的摘要
    ///
    /// - Parameters:
    ///   - summary: 一件工作的摘要
    ///   - groupName: 預期的分組名稱
    @Test(arguments: MigrationSummaryTests.summaries)
    func groupName_各種工作_由工作與結果組成(summary: MigrationSummary, groupName: String) {
        // When
        // 切換後的比對另外送出比對的結果，分組使用對齊的結果
        let values = summary.telemetryValues
        let outcome = values["alignment"] ?? values["outcome"]

        // Then
        #expect(summary.groupName == groupName)
        #expect(outcome.map { groupName.hasSuffix(".\($0)") } == true)
    }
}

// MARK: - Private Method

private extension MigrationSummaryTests {

    /// 組出切換後一次比對結果不同的摘要
    ///
    /// - Parameters:
    ///   - counts: 改動 SwiftData 的筆數，沒有對齊時為 `nil`
    ///   - failure: 沒有讓兩邊相同的原因，已經相同時為 `nil`
    /// - Returns: 切換後比對與對齊的摘要
    static func makeAlignmentSummary(
        counts: ReverseAlignment.Counts?,
        failure: AlignmentFailure?
    ) -> MigrationSummary {
        .aligned(
            MigrationAlignmentSummary(
                comparison: MigrationComparisonSummary(
                    result: LedgerComparisonResult(outcome: .mismatched, issues: []),
                    recordCounts: [:],
                    status: nil,
                    at: MigrationTestDevice.launchTime
                ),
                counts: counts,
                orderCountMissingPhotos: 0,
                failure: failure,
                durationSeconds: 1
            )
        )
    }
}
