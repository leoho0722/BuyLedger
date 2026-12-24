//
//  LegacyFeeItem.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/23.
//

import Foundation

/// 讀出的一筆費用項目，列舉保留紀錄存的原始字串
struct LegacyFeeItem: Equatable, Sendable {

    // MARK: - Properties

    /// 費用項目名稱
    var name: String

    /// 計算方式的原始字串
    var calculation: String

    /// 比例基準的原始字串
    var rateBase: String

    /// 尾數處理的原始字串
    var rounding: String

    /// 帶入新訂單的預設值
    var defaultValue: Decimal

    /// 新訂單是否自動帶入此項目
    var appliesToNewOrders: Bool
}

// MARK: - Init

extension LegacyFeeItem {

    /// 由紀錄轉換，寫在 extension 才能保留合成的 memberwise init
    ///
    /// - Parameter record: 費用項目紀錄
    init(_ record: FeeItemRecord) {
        name = record.name
        calculation = record.calculation
        rateBase = record.rateBase
        rounding = record.rounding
        defaultValue = record.defaultValue
        appliesToNewOrders = record.appliesToNewOrders
    }

    /// 由 App 使用的費用項目轉換，內容和存成紀錄後再讀出相同
    ///
    /// - Parameter item: 費用項目
    init(_ item: FeeItemInfo) {
        name = item.name
        calculation = item.calculation.rawValue
        rateBase = item.rateBase.rawValue
        rounding = item.rounding.rawValue
        defaultValue = item.defaultValue
        appliesToNewOrders = item.appliesToNewOrders
    }
}
