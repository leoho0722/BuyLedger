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
        rounded(scale: 0, mode: .up)
    }

    /// 對 `Decimal` 套用四捨五入到整數
    ///
    /// - Returns: 四捨五入後的整數 Decimal
    func roundedHalfUpToInteger() -> Decimal {
        rounded(scale: 0, mode: .plain)
    }

    /// 對 `Decimal` 套用無條件捨去到整數
    ///
    /// - Returns: 無條件捨去後的整數 Decimal
    func roundedDownToInteger() -> Decimal {
        rounded(scale: 0, mode: .down)
    }

    /// 四捨五入到小數十位，中點遠離零；毛利率、成長率與取整前的費用等除法結果用它固定位數
    ///
    /// - Returns: 最多十位小數的 Decimal
    func roundedToTenDecimalPlaces() -> Decimal {
        rounded(scale: 10, mode: .plain)
    }

    /// 把輸入的百分比換成比例，先四捨五入到百分比兩位小數 (中點遠離零) 再除以 100
    ///
    /// - Returns: 比例，例如百分比 3.666 為 0.0367
    /// - Note: 只用於費率；報價的目標毛利不捨入，直接除以 100
    func rateFromPercentage() -> Decimal {
        rounded(scale: 2, mode: .plain) / 100
    }
}

// MARK: - Private Method

private extension Decimal {

    /// 依指定的捨入模式把 `Decimal` 取到指定的小數位數
    ///
    /// - Parameters:
    ///   - scale: 保留的小數位數，0 為取到整數
    ///   - mode: 捨入模式
    /// - Returns: 捨入後的 `Decimal`
    func rounded(scale: Int, mode: NSDecimalNumber.RoundingMode) -> Decimal {
        var source = self
        var result = Decimal()
        NSDecimalRound(
            &result,
            &source,
            scale,
            mode
        )
        return result
    }
}
