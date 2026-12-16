//
//  FeeBaseAmounts.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/11/18.
//

import Foundation

/// 費用計算用的兩種基準金額，費用項目依自身的比例基準取用其中一種
struct FeeBaseAmounts: Equatable, Sendable {

    // MARK: - Properties

    /// 國外刷卡支付金額，即商品成本加上來源國當地運費
    let foreignCardPayment: Decimal

    /// 收款金額，不受無卡補款或折抵影響
    let chargedAmount: Decimal

    // MARK: - Init

    /// 以已算出的兩種基準金額建立
    ///
    /// - Parameters:
    ///   - foreignCardPayment: 國外刷卡支付金額
    ///   - chargedAmount: 收款金額
    init(foreignCardPayment: Decimal, chargedAmount: Decimal) {
        self.foreignCardPayment = foreignCardPayment
        self.chargedAmount = chargedAmount
    }

    /// 以訂單上的成本與收款金額建立，國外刷卡支付金額為商品成本加上來源國當地運費
    ///
    /// - Parameters:
    ///   - itemCost: 商品成本
    ///   - foreignDomesticShipping: 商品來源國的國內運費成本
    ///   - chargedAmount: 收款金額
    init(itemCost: Decimal, foreignDomesticShipping: Decimal, chargedAmount: Decimal) {
        foreignCardPayment = itemCost + foreignDomesticShipping
        self.chargedAmount = chargedAmount
    }
}

// MARK: - Internal Method

extension FeeBaseAmounts {

    /// 取出比例基準對應的基準金額
    ///
    /// - Parameter rateBase: 費用的比例基準
    /// - Returns: 比例基準對應的金額，國外刷卡支付金額或收款金額
    func amount(for rateBase: FeeRateBase) -> Decimal {
        switch rateBase {
        case .foreignCardPayment:
            foreignCardPayment

        case .chargedAmount:
            chargedAmount
        }
    }
}
