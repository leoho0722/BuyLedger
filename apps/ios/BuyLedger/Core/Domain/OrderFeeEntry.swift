//
//  OrderFeeEntry.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/11/18.
//

import Foundation

/// 訂單上的一筆費用快照，帶入當下的完整設定，計算時不回頭讀取主檔
struct OrderFeeEntry: Codable, Equatable, Sendable {

    // MARK: - Properties

    /// 費用名稱
    let name: String

    /// 計算方式
    let calculation: FeeCalculation

    /// 比例基準；固定金額時不使用
    let rateBase: FeeRateBase

    /// 尾數處理方式
    let rounding: FeeRounding

    /// 數值；比例存小數，固定金額存 TWD
    let value: Decimal

    /// 費用來源
    let origin: FeeEntryOrigin
}

// MARK: - Internal Method

extension OrderFeeEntry {

    /// 依算法計算這筆費用的金額：固定金額取數值，比例取對應基準乘以數值，最後套用尾數處理
    ///
    /// - Parameter bases: 訂單的國外刷卡支付金額與收款金額
    /// - Returns: 套用尾數處理後的費用金額
    func amount(on bases: FeeBaseAmounts) -> Decimal {
        let rateBaseAmount: Decimal
        switch rateBase {
        case .foreignCardPayment:
            rateBaseAmount = bases.foreignCardPayment

        case .chargedAmount:
            rateBaseAmount = bases.chargedAmount
        }
        let unroundedAmount: Decimal
        switch calculation {
        case .fixedAmount:
            unroundedAmount = value

        case .rate:
            unroundedAmount = rateBaseAmount * value
        }
        return rounding.rounded(unroundedAmount)
    }

    /// 與同一張訂單上的另一筆同名費用合併，算法、基準與尾數處理都相同且不處理尾數時直接相加數值
    ///
    /// - Parameters:
    ///   - merged: 被合併的費用
    ///   - bases: 訂單的計算基準金額
    /// - Returns: 合併後的費用，名稱、來源與位置沿用這筆保留的費用
    func combined(with merged: OrderFeeEntry, on bases: FeeBaseAmounts) -> OrderFeeEntry {
        // 固定金額不比較基準
        let canAddValues = calculation == merged.calculation
            && rounding == .unrounded
            && merged.rounding == .unrounded
            && (calculation == .fixedAmount || rateBase == merged.rateBase)
        guard canAddValues else {
            return combinedAsFixedAmount(
                keptAmount: amount(on: bases),
                mergedAmount: merged.amount(on: bases)
            )
        }
        return OrderFeeEntry(
            name: name,
            calculation: calculation,
            rateBase: rateBase,
            rounding: rounding,
            value: value + merged.value,
            origin: origin
        )
    }

    /// 組成不處理尾數的固定金額費用，數值為兩筆已算出的金額相加，名稱、基準與來源沿用這筆保留的費用
    ///
    /// - Parameters:
    ///   - keptAmount: 這筆保留費用的金額
    ///   - mergedAmount: 被合併費用的金額
    /// - Returns: 數值為兩個金額相加的固定金額費用
    func combinedAsFixedAmount(keptAmount: Decimal, mergedAmount: Decimal) -> OrderFeeEntry {
        OrderFeeEntry(
            name: name,
            calculation: .fixedAmount,
            rateBase: rateBase,
            rounding: .unrounded,
            value: keptAmount + mergedAmount,
            origin: origin
        )
    }
}
