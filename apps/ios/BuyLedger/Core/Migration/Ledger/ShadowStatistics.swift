//
//  ShadowStatistics.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/24.
//

import BuyLedgerSharedMigration

/// 影子期的統計，重建或移開共用資料庫都不會歸零
struct ShadowStatistics: Equatable, Sendable {

    // MARK: - Properties

    /// 第一次在共用資料庫重做寫入的時間，還沒開始時為 `nil`
    var startedAt: EpochMilliseconds?

    /// 重做的寫入次數
    var writeCount = 0

    /// 比對的次數
    var checkCount = 0

    /// 不符的次數
    var mismatchCount = 0

    /// 因為有寫入沒有重做而不同的次數
    var queueLostCount = 0

    /// 最後一次比對的時間，沒有比對過時為 `nil`
    var lastCheckAt: EpochMilliseconds?

    /// 最後一次比對的結果，沒有比對過或讀不懂時為 `nil`
    var lastCheckOutcome: ComparisonOutcome?
}

// MARK: - Init

extension ShadowStatistics {

    /// 由共用模組的統計轉換；寫在 extension 才能保留合成的 memberwise init
    ///
    /// - Parameter statistics: 共用模組讀出的統計
    init(_ statistics: SharedMigration.ShadowStatistics) {
        self.init(
            startedAt: statistics.startedAtEpochMillis.map { EpochMilliseconds($0) },
            writeCount: Int(statistics.writeCount),
            checkCount: Int(statistics.checkCount),
            mismatchCount: Int(statistics.mismatchCount),
            queueLostCount: Int(statistics.queueLostCount),
            lastCheckAt: statistics.lastCheckAtEpochMillis.map { EpochMilliseconds($0) },
            lastCheckOutcome: statistics.lastCheckOutcome.map { ComparisonOutcome($0) }
        )
    }
}
