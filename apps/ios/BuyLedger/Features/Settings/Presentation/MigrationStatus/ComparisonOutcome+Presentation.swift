//
//  ComparisonOutcome+Presentation.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/24.
//

import Foundation

// MARK: - Computed Properties

extension ComparisonOutcome {

    /// 狀態頁顯示的比對結果
    var title: LocalizedStringResource {
        switch self {
        case .matched:
            "settings.migration.label.comparisonMatched"

        case .resultMismatched:
            "settings.migration.label.comparisonResultMismatched"

        case .mismatched:
            "settings.migration.label.comparisonMismatched"

        case .queueLost:
            "settings.migration.label.comparisonQueueLost"

        case .legacyStoreEmpty:
            "settings.migration.label.comparisonLegacyStoreEmpty"
        }
    }
}
