//
//  FormulaCheckStatistics.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/24.
//

import BuyLedgerSharedMigration

/// 公式對照的統計，重建或移開共用資料庫都不會歸零
struct FormulaCheckStatistics: Equatable, Sendable {

    // MARK: - Properties

    /// 對照的次數
    var checkCount = 0

    /// 有任何一項不同的次數
    var mismatchCount = 0

    /// 最後一次對照的時間，沒有對照過時為 `nil`
    var lastCheckAt: EpochMilliseconds?
}

// MARK: - Init

extension FormulaCheckStatistics {

    /// 由共用模組的統計轉換；寫在 extension 才能保留合成的 memberwise init
    ///
    /// - Parameter statistics: 共用模組讀出的統計
    init(_ statistics: SharedMigration.FormulaCheckStatistics) {
        self.init(
            checkCount: Int(statistics.checkCount),
            mismatchCount: Int(statistics.mismatchCount),
            lastCheckAt: statistics.lastCheckAtEpochMillis.map { EpochMilliseconds($0) }
        )
    }
}
