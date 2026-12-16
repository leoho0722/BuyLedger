//
//  FeeCalculation.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/11/18.
//

import Foundation

/// 費用項目的計算方式
enum FeeCalculation: String, CaseIterable, Codable, Sendable {

    /// 固定金額，數值以 TWD 計
    case fixedAmount

    /// 比例，數值乘上比例基準後計算
    case rate
}

// MARK: - Computed Properties

extension FeeCalculation {

    /// 算法選項的顯示文字
    var title: LocalizedStringResource {
        switch self {
        case .fixedAmount:
            "orders.lookup.label.calculationFixedAmount"

        case .rate:
            "orders.lookup.label.calculationRate"
        }
    }
}
