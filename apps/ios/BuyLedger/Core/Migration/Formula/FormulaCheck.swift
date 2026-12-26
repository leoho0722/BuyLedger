//
//  FormulaCheck.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/24.
//

import BuyLedgerShared
import Foundation

/// 以同一份 SwiftData 快照對照兩邊的公式，並記下不同的項目與次數
struct FormulaCheck: Sendable {

    // MARK: - Properties

    /// 逐筆訂單的對照
    private let comparison: FormulaComparison

    /// 記下結果的共用資料庫
    private let ledger: SharedLedger

    // MARK: - Init

    /// 建立對照的方式
    ///
    /// - Parameter ledger: 記下結果的共用資料庫
    init(ledger: SharedLedger) {
        self.ledger = ledger
        comparison = FormulaComparison(
            reconciliation: KotlinReference(ledger.environment.object.formulaReconciliation())
        )
    }
}

// MARK: - Internal Method

extension FormulaCheck {

    /// 對照每一筆訂單，並記下結果；沒有訂單時沒有東西可以對照，不計次數
    ///
    /// - Parameter orders: 同一份快照的訂單
    func run(on orders: [LegacyOrder]) async {
        guard !orders.isEmpty else {
            return
        }

        await ledger.recordFormulaCheck(comparison.mismatches(in: orders))
    }
}
