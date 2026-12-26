//
//  InsightsTrendBucket.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/10/16.
//

import BuyLedgerSharedPresentation
import Foundation

/// 走勢圖單一期間的標籤與淨獲利
struct InsightsTrendBucket: Equatable, Sendable {

    // MARK: - Properties

    /// 圖表上顯示的期間標籤，由共用模組依時區算好，不隨語言改變
    let label: String

    /// 該期間的淨獲利，共用模組交出的字串讀不懂時為 `nil`
    let profit: Decimal?
}

// MARK: - Init

extension InsightsTrendBucket {

    /// 由共用模組的走勢段建立
    ///
    /// - Parameters:
    ///   - item: 共用模組的走勢段
    ///   - reader: 讀取以字串交出的數值
    @MainActor
    init(_ item: SharedPresentation.insights.InsightsTrendItem, reader: SharedFieldReader) {
        self.init(
            label: item.label,
            profit: reader.decimal(item.profit, field: "trend.profit")
        )
    }
}
