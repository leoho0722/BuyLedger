//
//  InsightsHeatmap.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/10/16.
//

import BuyLedgerSharedPresentation
import Foundation

/// 分析頁下單熱力圖的格子資料，以過去幾週的週次與星期為座標記錄每天的下單筆數
struct InsightsHeatmap: Equatable, Sendable {

    // MARK: - Properties

    /// 熱力圖涵蓋的週數，由最早的一週排到本週
    static let weekCount = 8

    /// 每個週次與星期組合的下單筆數，沒有訂單的格子不在字典內
    let cells: [Key: Int]

    /// 整張熱力圖中最高的單日訂單筆數，沒有資料時為 1
    let maxCount: Int
}

// MARK: - Init

extension InsightsHeatmap {

    /// 由共用模組的熱力圖建立
    ///
    /// - Parameter heatmap: 共用模組的熱力圖，每個座標最多一格
    init(_ heatmap: SharedPresentation.insights.InsightsOrderHeatmap) {
        var cells: [Key: Int] = [:]
        for cell in heatmap.cells {
            cells[Key(week: Int(cell.week), weekday: Int(cell.weekday))] = Int(cell.orderCount)
        }
        self.init(cells: cells, maxCount: Int(heatmap.maxCount))
    }
}

// MARK: - Nested Types

extension InsightsHeatmap {

    /// 熱力圖上一個格子的座標
    struct Key: Hashable, Sendable {

        /// 第幾週 (0 為最早、7 為本週)
        let week: Int

        /// 第幾天 (0 為週一、6 為週日)
        let weekday: Int
    }
}

// MARK: - Computed Properties

extension InsightsHeatmap {

    /// 整張圖的無障礙摘要；沒有訂單時不朗讀最高筆數
    var accessibilitySummary: LocalizedStringResource {
        if cells.isEmpty {
            LocalizedStringResource(
                "insights.chart.accessibility.heatmapEmpty",
                defaultValue: "\(Self.weekCount)"
            )
        } else {
            LocalizedStringResource(
                "insights.chart.accessibility.heatmapSummary",
                defaultValue: "\(Self.weekCount)\(maxCount)"
            )
        }
    }
}

// MARK: - Internal Method

extension InsightsHeatmap {

    /// 依 App 語言取得由週一起排的 7 個星期縮寫，和格子的 `weekday` 同順序
    ///
    /// - Parameter locale: App 選定的 `locale`
    /// - Returns: 由週一排到週日的星期縮寫
    func weekdayLabels(locale: Locale) -> [String] {
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = locale
        let symbols = calendar.veryShortStandaloneWeekdaySymbols
        // 系統的縮寫固定由週日排起，格子由週一排起
        return symbols.indices.map {
            symbols[($0 + 1) % symbols.count]
        }
    }
}
