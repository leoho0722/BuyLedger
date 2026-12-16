//
//  FeeRateBase.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/11/18.
//

import Foundation

/// 比例費用所乘上的金額基準
enum FeeRateBase: String, CaseIterable, Codable, Sendable {

    /// 國外刷卡支付金額，即商品成本加上來源國當地運費
    case foreignCardPayment

    /// 收款金額，不受無卡補款或折抵影響
    case chargedAmount
}

// MARK: - Computed Properties

extension FeeRateBase {

    /// 比例基準選項的顯示文字
    var title: LocalizedStringResource {
        switch self {
        case .foreignCardPayment:
            "orders.lookup.label.rateBaseForeignCardPayment"

        case .chargedAmount:
            "orders.lookup.label.rateBaseChargedAmount"
        }
    }
}
