//
//  OrderFeeEntry+Fixture.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/15.
//

import Foundation

@testable import BuyLedger

// MARK: - Internal Method

extension OrderFeeEntry {

    /// 建立測試用費用，未指定的欄位取固定預設值：比例、收款、不處理尾數、數值 0、來源為其他
    ///
    /// - Parameters:
    ///   - name: 費用名稱
    ///   - calculation: 計算方式
    ///   - rateBase: 比例基準
    ///   - rounding: 尾數處理方式
    ///   - value: 數值；比例費用是比例 (0.05 代表 5%)，固定金額是新台幣金額
    ///   - origin: 費用來源
    /// - Returns: 套用參數後的費用
    static func fixture(
        name: String = "fixture-fee",
        calculation: FeeCalculation = .rate,
        rateBase: FeeRateBase = .chargedAmount,
        rounding: FeeRounding = .unrounded,
        value: Decimal = 0,
        origin: FeeEntryOrigin = .other
    ) -> OrderFeeEntry {
        OrderFeeEntry(
            name: name,
            calculation: calculation,
            rateBase: rateBase,
            rounding: rounding,
            value: value,
            origin: origin
        )
    }
}
