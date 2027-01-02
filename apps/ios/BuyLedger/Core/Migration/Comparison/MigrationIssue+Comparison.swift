//
//  MigrationIssue+Comparison.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/24.
//

// MARK: - Init

extension MigrationIssue {

    /// 由一筆紀錄的差異建立
    ///
    /// - Parameter difference: 兩邊不同的一筆紀錄
    init(_ difference: LedgerDifference) {
        self.init(
            .shadowRecordMismatch,
            entity: difference.entity,
            reference: difference.reference,
            detail: difference.detail
        )
    }

    /// 由一種幣別的合計差異建立，只有幣別與合計的名稱
    ///
    /// - Parameter difference: 兩邊不同的合計
    init(_ difference: LedgerTotalDifference) {
        self.init(
            .shadowTotalMismatch,
            entity: .order,
            reference: difference.currency,
            detail: difference.totalNames.joined(separator: ", ")
        )
    }
}
