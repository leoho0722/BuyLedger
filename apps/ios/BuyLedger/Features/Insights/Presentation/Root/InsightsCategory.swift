//
//  InsightsCategory.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/10/16.
//

import BuyLedgerSharedPresentation
import Foundation

/// 類別排行的單列資料
struct InsightsCategory: Equatable, Sendable {

    // MARK: - Properties

    /// 類別名稱
    let name: String

    /// 該類別累計獲利，共用模組交出的字串讀不懂時為 `nil`
    let profit: Decimal?

    /// 相對第一名類別獲利的比例，介於 0 與 1 之間，供進度條使用
    let ratio: Double
}

// MARK: - Init

extension InsightsCategory {

    /// 由共用模組的類別排行列建立
    ///
    /// - Parameters:
    ///   - item: 共用模組的類別排行列
    ///   - reader: 讀取以字串交出的數值
    @MainActor
    init(_ item: SharedPresentation.insights.InsightsCategoryItem, reader: SharedFieldReader) {
        self.init(
            name: item.name,
            profit: reader.decimal(item.profit, field: "categories.profit"),
            ratio: item.ratio
        )
    }
}

// MARK: - Identifiable

extension InsightsCategory: Identifiable {

    /// 用類別名稱當識別值
    var id: String {
        name
    }
}
