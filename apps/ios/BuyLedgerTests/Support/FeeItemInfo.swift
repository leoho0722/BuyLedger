//
//  FeeItemInfo.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/11/18.
//

import Foundation

@testable import BuyLedger

/// 測試放進與讀回共用資料庫的費用項目
struct FeeItemInfo: Equatable, Sendable {

    // MARK: - Properties

    /// 費用項目名稱
    let name: String

    /// 計算方式
    let calculation: FeeCalculation

    /// 比例基準；固定金額時不使用
    let rateBase: FeeRateBase

    /// 尾數處理方式
    let rounding: FeeRounding

    /// 預設值；比例存小數 (5% 存 0.05)，固定金額存 TWD
    let defaultValue: Decimal

    /// 新訂單是否自動帶入此項目
    let appliesToNewOrders: Bool
}
