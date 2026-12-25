//
//  OrderEditFee.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedCoreModel
import BuyLedgerSharedPresentation
import Foundation

/// 訂單表單裡的一筆費用
struct OrderEditFee: Equatable, Sendable {

    // MARK: - Properties

    /// 費用名稱，在一張訂單裡不重複
    let name: String

    /// 計算方式
    let calculation: FeeCalculation

    /// 輸入欄的數值：比例是百分比，固定金額是新台幣金額；讀不懂時為 `nil`，不提供編輯
    let value: Decimal?
}

// MARK: - Init

extension OrderEditFee {

    /// 由共用模組的費用建立
    ///
    /// - Parameters:
    ///   - fee: 共用模組的費用
    ///   - reader: 讀取以字串交出的數值
    @MainActor
    init(_ fee: SharedPresentation.orderedit.OrderEditFee, reader: SharedFieldReader) {
        self.init(
            name: fee.name,
            calculation: FeeCalculation(fee.calculation),
            value: reader.decimal(fee.value.value, field: "feeValue")
        )
    }
}

// MARK: - Internal Method

extension OrderEditFee {

    /// 不能編輯時顯示的數值：比例是百分比，固定金額是新台幣金額
    ///
    /// - Parameter locale: 畫面目前套用的語言與地區
    /// - Returns: 數值的文字；讀不懂時為「—」
    func valueText(locale: Locale) -> String {
        switch calculation {
        case .rate:
            let percentFormat = Decimal.FormatStyle.Percent(locale: locale)
                .precision(.fractionLength(0...2))
            return value.map { $0.rateFromPercentage() }
                .formatted(.optionalPlaceholder(percentFormat))

        case .fixedAmount:
            return value.formatted(.optionalPlaceholder(.twd(locale: locale)))
        }
    }
}
