//
//  LedgerComparisonResult.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/24.
//

/// 一次比對的結果與要記下的差異
struct LedgerComparisonResult: Equatable, Sendable {

    // MARK: - Properties

    /// 比對的結果
    let outcome: ComparisonOutcome

    /// 要記下的差異，只有代碼、編號與欄位名稱
    let issues: [MigrationIssue]

    /// 比對時 SwiftData 的資料集 checksum
    var legacyChecksum: String?
}

// MARK: - Init

extension LedgerComparisonResult {

    /// 依差異決定結果；寫在 extension 才能保留合成的 memberwise init
    ///
    /// - Parameters:
    ///   - suspicion: 比對之前兩邊可能不同的原因
    ///   - dataIssues: 資料的差異
    ///   - resultIssues: 金額合計與讀取結果的差異
    ///   - legacyChecksum: SwiftData 的資料集 checksum
    init(
        after suspicion: MirrorSequenceTracker.Suspicion?,
        dataIssues: [MigrationIssue] = [],
        resultIssues: [MigrationIssue] = [],
        legacyChecksum: String
    ) {
        self.init(
            outcome: ComparisonOutcome(
                suspicion: suspicion,
                isDataEqual: dataIssues.isEmpty,
                areResultsEqual: resultIssues.isEmpty
            ),
            issues: dataIssues + resultIssues,
            legacyChecksum: legacyChecksum
        )
    }
}
