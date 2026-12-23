//
//  ParityFeeItem.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/23.
//

@testable import BuyLedger

/// 對照檔內的費用項目
struct ParityFeeItem: Codable, Sendable {

    // MARK: - Properties

    /// 費用項目名稱
    var name: String

    /// 計算方式
    var calculation = FeeCalculation.rate

    /// 比例基準
    var rateBase = FeeRateBase.chargedAmount

    /// 尾數處理方式
    var rounding = FeeRounding.roundHalfUp

    /// 帶入新訂單的預設值
    var defaultValue: CanonicalDecimal = "0.05"

    /// 新訂單是否自動帶入
    var appliesToNewOrders = true
}

// MARK: - Init

extension ParityFeeItem {

    /// 由 App 的費用項目轉換，寫在 extension 才能保留合成的 memberwise init
    ///
    /// - Parameter info: 費用項目
    init(_ info: FeeItemInfo) {
        self.init(
            name: info.name,
            calculation: info.calculation,
            rateBase: info.rateBase,
            rounding: info.rounding,
            defaultValue: CanonicalDecimal(info.defaultValue),
            appliesToNewOrders: info.appliesToNewOrders
        )
    }
}

// MARK: - Computed Properties

extension ParityFeeItem {

    /// App 使用的費用項目
    var feeItemInfo: FeeItemInfo {
        FeeItemInfo(
            name: name,
            calculation: calculation,
            rateBase: rateBase,
            rounding: rounding,
            defaultValue: defaultValue.value,
            appliesToNewOrders: appliesToNewOrders
        )
    }

    /// 資料庫內的紀錄
    var record: FeeItemRecord {
        FeeItemRecord(
            name: name,
            calculation: calculation.rawValue,
            rateBase: rateBase.rawValue,
            rounding: rounding.rawValue,
            defaultValue: defaultValue.value,
            appliesToNewOrders: appliesToNewOrders
        )
    }
}
