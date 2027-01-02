//
//  ParityFeeEntry.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/22.
//

@testable import BuyLedger

/// 對照檔內的一筆費用，欄位名與 `OrderFeeEntry` 相同
struct ParityFeeEntry: Codable, Sendable {

    // MARK: - Properties

    /// 費用名稱
    var name: String

    /// 計算方式
    var calculation = FeeCalculation.rate

    /// 比例基準
    var rateBase = FeeRateBase.chargedAmount

    /// 尾數處理方式
    var rounding = FeeRounding.unrounded

    /// 數值；比例存小數，固定金額存新台幣金額
    var value: CanonicalDecimal

    /// 費用來源
    var origin = FeeEntryOrigin.other
}

// MARK: - Init

extension ParityFeeEntry {

    /// 由公式使用的費用轉換，寫在 extension 才能保留合成的 memberwise init
    ///
    /// - Parameter entry: 要寫進對照檔的費用
    init(_ entry: OrderFeeEntry) {
        self.init(
            name: entry.name,
            calculation: entry.calculation,
            rateBase: entry.rateBase,
            rounding: entry.rounding,
            value: CanonicalDecimal(entry.value),
            origin: entry.origin
        )
    }
}

// MARK: - Computed Properties

extension ParityFeeEntry {

    /// 還原成公式使用的費用
    var orderFeeEntry: OrderFeeEntry {
        OrderFeeEntry(
            name: name,
            calculation: calculation,
            rateBase: rateBase,
            rounding: rounding,
            value: value.value,
            origin: origin
        )
    }
}
