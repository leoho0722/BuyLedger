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
