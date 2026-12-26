//
//  FeeItemListRow.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedPresentation
import Foundation

/// 費用項目清單的一列
struct FeeItemListRow: Equatable, Sendable {

    // MARK: - Properties

    /// 費用項目名稱，清單內不重複
    let name: String

    /// 計算方式，決定 `defaultValue` 的單位
    let calculation: FeeCalculation

    /// 保存的預設值：比例是小數 (0.05 代表 5%)，固定金額是新台幣金額；讀不懂時為 `nil`
    let defaultValue: Decimal?
}

// MARK: - Init

extension FeeItemListRow {

    /// 由共用模組的一列建立
    ///
    /// - Parameters:
    ///   - row: 共用模組的一列
    ///   - reader: 讀取以字串交出的數值
    @MainActor
    init(_ row: SharedPresentation.lookups.feeitems.FeeItemRow, reader: SharedFieldReader) {
        self.init(
            name: row.name,
            calculation: FeeCalculation(row.calculation),
            defaultValue: reader.decimal(row.defaultValue, field: "items.defaultValue")
        )
    }
}

// MARK: - Internal Method

extension FeeItemListRow {

    /// 組出列的副標題：比例顯示百分比，固定金額顯示 TWD 金額，數值讀不懂時顯示「—」
    ///
    /// - Parameter locale: 畫面語系，數值以它格式化
    /// - Returns: 副標題
    func subtitle(locale: Locale) -> LocalizedStringResource {
        switch calculation {
        case .rate:
            let percentFormat: Decimal.FormatStyle.Percent = .percent
                .precision(.fractionLength(0...2))
                .locale(locale)
            let percent = OptionalPlaceholderFormatStyle(percentFormat).format(defaultValue)
            return LocalizedStringResource(
                "orders.lookup.label.feeItemRateSubtitle",
                defaultValue: "\(percent)"
            )

        case .fixedAmount:
            let amount = OptionalPlaceholderFormatStyle(.twd(locale: locale)).format(defaultValue)
            return LocalizedStringResource(
                "orders.lookup.label.feeItemFixedSubtitle",
                defaultValue: "\(amount)"
            )
        }
    }
}
