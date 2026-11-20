//
//  FeeBackfillTestSupport.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/11/18.
//

import Foundation
import Testing

@testable import BuyLedger

/// 費用回填與 V17 → V18 遷移測試共用的預期值與日期建立工具
enum FeeBackfillTestSupport {

}

// MARK: - Internal Method

extension FeeBackfillTestSupport {

    /// 建立訂單上刷卡手續費的預期值
    ///
    /// - Parameter rate: 十進位字串表示的費率
    /// - Returns: 來源為 `other` 的費用快照
    static func cardFeeEntry(_ rate: String) -> PersistedFeeEntry {
        PersistedFeeEntry(
            name: "刷卡手續費",
            calculation: "rate",
            rateBase: "foreignCardPayment",
            rounding: "unrounded",
            value: Decimal.literal(rate),
            origin: "other"
        )
    }

    /// 建立訂單上平台手續費的預期值
    ///
    /// - Parameter rate: 十進位字串表示的費率
    /// - Returns: 來源為 `orderSource` 的費用快照
    static func platformFeeEntry(_ rate: String) -> PersistedFeeEntry {
        PersistedFeeEntry(
            name: "平台手續費",
            calculation: "rate",
            rateBase: "chargedAmount",
            rounding: "roundUp",
            value: Decimal.literal(rate),
            origin: "orderSource"
        )
    }

    /// 建立訂單上金流手續費的預期值
    ///
    /// - Parameter rate: 十進位字串表示的費率
    /// - Returns: 來源為 `paymentMethod` 的費用快照
    static func paymentFeeEntry(_ rate: String) -> PersistedFeeEntry {
        PersistedFeeEntry(
            name: "金流手續費",
            calculation: "rate",
            rateBase: "chargedAmount",
            rounding: "unrounded",
            value: Decimal.literal(rate),
            origin: "paymentMethod"
        )
    }

    /// 建立訂單來源設定上平台手續費的預期值
    ///
    /// - Parameter rate: 十進位字串表示的費率
    /// - Returns: 平台手續費的費用項目值
    static func platformFeeValue(_ rate: String) -> PersistedFeeItemValue {
        PersistedFeeItemValue(feeItemName: "平台手續費", value: Decimal.literal(rate))
    }

    /// 建立接受的付款方式設定上金流手續費的預期值
    ///
    /// - Parameter rate: 十進位字串表示的費率
    /// - Returns: 金流手續費的費用項目值
    static func paymentFeeValue(_ rate: String) -> PersistedFeeItemValue {
        PersistedFeeItemValue(feeItemName: "金流手續費", value: Decimal.literal(rate))
    }

    /// 以格里曆與 GMT 建立固定的日期，不依賴系統時區與現在時間
    ///
    /// - Parameters:
    ///   - year: 年
    ///   - month: 月
    ///   - day: 日
    /// - Returns: 該日 GMT 零時的 `Date`；無法建立時記錄測試問題並回傳 1970 年 1 月 1 日
    static func date(year: Int, month: Int, day: Int) -> Date {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        let components = DateComponents(year: year, month: month, day: day)
        guard let date = calendar.date(from: components) else {
            Issue.record("無法建立日期：\(year)-\(month)-\(day)")
            return Date(timeIntervalSince1970: 0)
        }
        return date
    }
}
