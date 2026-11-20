//
//  Decimal+Extensions.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/5/1.
//

import Foundation

// MARK: - Internal Method

extension Decimal {

    /// 對 `Decimal` 套用無條件進位到整數
    ///
    /// - Returns: 無條件進位後的整數 Decimal
    func roundedUpToInteger() -> Decimal {
        roundedToInteger(.up)
    }

    /// 對 `Decimal` 套用四捨五入到整數
    ///
    /// - Returns: 四捨五入後的整數 Decimal
    func roundedHalfUpToInteger() -> Decimal {
        roundedToInteger(.plain)
    }

    /// 對 `Decimal` 套用無條件捨去到整數
    ///
    /// - Returns: 無條件捨去後的整數 Decimal
    func roundedDownToInteger() -> Decimal {
        roundedToInteger(.down)
    }
}

// MARK: - Private Method

private extension Decimal {

    /// 依指定的捨入模式把 `Decimal` 取到整數
    ///
    /// - Parameter mode: 捨入模式
    /// - Returns: 取到整數後的 `Decimal`
    func roundedToInteger(_ mode: NSDecimalNumber.RoundingMode) -> Decimal {
        var source = self
        var result = Decimal()
        NSDecimalRound(&result, &source, 0, mode)
        return result
    }
}
