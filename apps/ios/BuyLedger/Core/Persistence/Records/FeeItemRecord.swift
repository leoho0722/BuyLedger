//
//  FeeItemRecord.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/11/18.
//

import Foundation
import SwiftData

/// SwiftData 持久化的「費用項目主檔」記錄
@Model
final class FeeItemRecord {

    // MARK: - Properties

    /// 以費用項目名稱建立索引，供查詢與更新
    #Index<FeeItemRecord>([\.name])

    /// 費用項目名稱；同時作為 upsert 識別值
    var name: String

    /// 計算方式的原始字串 (`rate`、`fixedAmount`)
    var calculation: String

    /// 比例基準的原始字串 (`foreignCardPayment`、`chargedAmount`)
    var rateBase: String

    /// 尾數處理的原始字串 (`unrounded`、`roundUp`、`roundHalfUp`、`roundDown`)
    var rounding: String

    /// 帶入新訂單的預設值；比例存小數，固定金額存 TWD
    var defaultValue: Decimal

    /// 新訂單是否自動帶入此項目
    var appliesToNewOrders: Bool

    // MARK: - Init

    /// 建立指定名稱與計算設定的費用項目記錄
    ///
    /// - Parameters:
    ///   - name: 費用項目名稱
    ///   - calculation: 計算方式的原始字串
    ///   - rateBase: 比例基準的原始字串
    ///   - rounding: 尾數處理的原始字串
    ///   - defaultValue: 帶入新訂單的預設值
    ///   - appliesToNewOrders: 新訂單是否自動帶入此項目
    init(
        name: String,
        calculation: String,
        rateBase: String,
        rounding: String,
        defaultValue: Decimal,
        appliesToNewOrders: Bool
    ) {
        self.name = name
        self.calculation = calculation
        self.rateBase = rateBase
        self.rounding = rounding
        self.defaultValue = defaultValue
        self.appliesToNewOrders = appliesToNewOrders
    }
}
