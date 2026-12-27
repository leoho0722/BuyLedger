//
//  ComparisonOutcome.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/24.
//

import BuyLedgerSharedMigration

/// 切換之前一次比對的結果，決定能不能切換與要不要重建共用資料庫
enum ComparisonOutcome: CaseIterable, Sendable {

    /// 兩邊相同
    case matched

    /// 資料相同，但金額合計或讀取的結果不同
    case resultMismatched

    /// 資料不同
    case mismatched

    /// SwiftData 沒有訂單，共用資料庫卻有
    case legacyStoreEmpty
}

// MARK: - Computed Properties

extension ComparisonOutcome {

    /// 交給共用模組記錄的結果
    var sharedOutcome: SharedMigration.ComparisonOutcome {
        switch self {
        case .matched:
            .MATCHED

        case .resultMismatched:
            .RESULT_MISMATCHED

        case .mismatched:
            .MISMATCHED

        case .legacyStoreEmpty:
            .LEGACY_STORE_EMPTY
        }
    }
}
