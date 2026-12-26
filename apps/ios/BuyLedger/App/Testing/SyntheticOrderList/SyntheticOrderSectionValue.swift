//
//  SyntheticOrderSectionValue.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerShared
import Foundation

#if DEBUG

/// 合成訂單清單中同一天的列
struct SyntheticOrderSectionValue: Equatable, Sendable {

    // MARK: - Properties

    /// 這一天在 UTC 的 0 點
    let date: Date

    /// 這一天的列，依時間先後排列
    let rows: [SyntheticOrderRowValue]
}

// MARK: - Init

extension SyntheticOrderSectionValue {

    /// 由共用模組的區段建立，列由呼叫端對映
    ///
    /// - Parameters:
    ///   - section: 共用模組的區段
    ///   - rows: 這個區段已經對映的列
    init(section: SyntheticOrderSection, rows: [SyntheticOrderRowValue]) {
        self.init(date: EpochMilliseconds(section.dayStartEpochMillis).date, rows: rows)
    }
}

// MARK: - Identifiable

extension SyntheticOrderSectionValue: Identifiable {

    /// 日期，每個區段都不同
    var id: Date { date }
}

#endif
