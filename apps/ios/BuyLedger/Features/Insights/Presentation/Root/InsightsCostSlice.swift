//
//  InsightsCostSlice.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import Foundation

/// 成本結構卡的單一項目，圓環與圖例都由它呈現，金額已轉為 `Double` 並附上本地化描述
struct InsightsCostSlice: Equatable, Sendable {

    // MARK: - Properties

    /// 項目的種類，固定區塊與費用項目分開，識別值由它導出
    let kind: OrderSummary.CostKind

    /// 項目標題，固定區塊由畫面依環境 `locale` 解析，費用項目原樣顯示
    let title: InsightsCostSegment.Title

    /// 圓環計算占比用的數值，金額讀不懂時為 `nil`
    let value: Double?

    /// 圖例顯示與輔助技術朗讀的本地化金額，金額讀不懂時為「—」
    let valueDescription: String

    /// 畫面依此選擇顏色的語意色調
    let tone: InsightsCostSegment.Tone
}

// MARK: - Init

extension InsightsCostSlice {

    /// 由成本區塊建立
    ///
    /// - Parameters:
    ///   - segment: 成本區塊
    ///   - locale: App 選定、用於金額描述的 `locale`
    init(_ segment: InsightsCostSegment, locale: Locale) {
        self.init(
            kind: segment.kind,
            title: segment.title,
            value: segment.value.map { NSDecimalNumber(decimal: $0).doubleValue },
            valueDescription: OptionalPlaceholderFormatStyle(.twd(locale: locale))
                .format(segment.value),
            tone: segment.tone
        )
    }
}

// MARK: - Identifiable

extension InsightsCostSlice: Identifiable {

    /// 以種類導出的識別字串，固定區塊與同名的費用項目不會相同
    var id: String {
        kind.identifier
    }
}
