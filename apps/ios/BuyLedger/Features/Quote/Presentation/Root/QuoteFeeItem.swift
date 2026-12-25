//
//  QuoteFeeItem.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedCoreModel
import BuyLedgerSharedPresentation
import Foundation

/// 報價試算費用清單的一筆費用
struct QuoteFeeItem: Equatable, Sendable {

    // MARK: - Properties

    /// 費用名稱，是使用者輸入的文字，清單內不重複
    let name: String

    /// 計算方式，決定 `value` 的單位
    let calculation: FeeCalculation

    /// 數值欄的內容：比例費用是百分比 (4.56 代表 4.56%)，固定金額是新台幣金額；讀不懂時為 `nil`
    let value: Decimal?
}

// MARK: - Init

extension QuoteFeeItem {

    /// 由共用模組的一筆費用建立
    ///
    /// - Parameters:
    ///   - fee: 共用模組的一筆費用
    ///   - reader: 讀取以字串交出的數值
    @MainActor
    init(_ fee: SharedPresentation.quote.QuoteFee, reader: SharedFieldReader) {
        let calculation: FeeCalculation
        switch fee.calculation {
        case .FIXED_AMOUNT:
            calculation = .fixedAmount

        case .RATE:
            calculation = .rate
        }
        self.init(
            name: fee.name,
            calculation: calculation,
            value: reader.decimal(fee.value, field: "fees.value")
        )
    }
}

// MARK: - Identifiable

extension QuoteFeeItem: Identifiable {

    /// 以費用名稱為識別值
    var id: String {
        name
    }
}
