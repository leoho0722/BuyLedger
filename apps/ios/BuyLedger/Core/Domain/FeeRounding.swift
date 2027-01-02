//
//  FeeRounding.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/11/18.
//

import Foundation

/// 費用金額的尾數處理方式
enum FeeRounding: String, CaseIterable, Codable, Sendable {

    /// 不處理尾數，保留小數
    case unrounded

    /// 無條件進位到整數
    case roundUp

    /// 四捨五入到整數
    case roundHalfUp

    /// 無條件捨去到整數
    case roundDown
}

// MARK: - Computed Properties

extension FeeRounding {

    /// 尾數處理選項的顯示文字
    var title: LocalizedStringResource {
        switch self {
        case .unrounded:
            "orders.lookup.label.roundingUnrounded"

        case .roundUp:
            "orders.lookup.label.roundingUp"

        case .roundHalfUp:
            "orders.lookup.label.roundingHalfUp"

        case .roundDown:
            "orders.lookup.label.roundingDown"
        }
    }
}

// MARK: - Internal Method

extension FeeRounding {

    /// 依尾數處理方式調整金額，整數化時對應無條件進位、四捨五入或無條件捨去
    ///
    /// - Parameter amount: 尚未套用尾數處理的金額
    /// - Returns: 套用尾數處理後的金額
    /// - Note: 取整前先捨入到小數十位；外幣換算除不盡時金額略小於精確值，直接捨去會少 1 元
    func rounded(_ amount: Decimal) -> Decimal {
        switch self {
        case .unrounded:
            amount

        case .roundUp:
            amount.roundedToTenDecimalPlaces().roundedUpToInteger()

        case .roundHalfUp:
            amount.roundedToTenDecimalPlaces().roundedHalfUpToInteger()

        case .roundDown:
            amount.roundedToTenDecimalPlaces().roundedDownToInteger()
        }
    }
}
