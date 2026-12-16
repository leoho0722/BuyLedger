//
//  FeeItemInfo+Fixture.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/11/18.
//

import Foundation

@testable import BuyLedger

// MARK: - Internal Method

extension FeeItemInfo {

    /// 建立測試用費用項目，未指定的欄位取固定預設值：比例、收款、不處理尾數、預設值 0、不自動帶入新訂單
    ///
    /// - Parameters:
    ///   - name: 費用項目名稱
    ///   - calculation: 計算方式
    ///   - rateBase: 比例基準
    ///   - rounding: 尾數處理方式
    ///   - defaultValue: 預設值
    ///   - appliesToNewOrders: 新訂單是否自動帶入此項目
    /// - Returns: 套用參數後的費用項目
    static func fixture(
        name: String = "fixture-fee-item",
        calculation: FeeCalculation = .rate,
        rateBase: FeeRateBase = .chargedAmount,
        rounding: FeeRounding = .unrounded,
        defaultValue: Decimal = 0,
        appliesToNewOrders: Bool = false
    ) -> FeeItemInfo {
        FeeItemInfo(
            name: name,
            calculation: calculation,
            rateBase: rateBase,
            rounding: rounding,
            defaultValue: defaultValue,
            appliesToNewOrders: appliesToNewOrders
        )
    }
}
