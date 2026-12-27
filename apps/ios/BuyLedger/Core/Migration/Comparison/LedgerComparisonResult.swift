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
    ///   - dataIssues: 資料的差異
    ///   - resultIssues: 金額合計與讀取結果的差異；資料不同時不影響結果
    ///   - legacyChecksum: SwiftData 的資料集 checksum
    init(
        dataIssues: [MigrationIssue] = [],
        resultIssues: [MigrationIssue] = [],
        legacyChecksum: String
    ) {
        let outcome: ComparisonOutcome
        if !dataIssues.isEmpty {
            outcome = .mismatched
        } else if !resultIssues.isEmpty {
            outcome = .resultMismatched
        } else {
            outcome = .matched
        }
        self.init(
            outcome: outcome,
            issues: dataIssues + resultIssues,
            legacyChecksum: legacyChecksum
        )
    }
}
