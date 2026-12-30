//
//  FeeBackfillRecordsTestSupport.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/11/18.
//

import Foundation
import SwiftData
import Testing

@testable import BuyLedger

/// 費用回填測試共用的預期值、讀回內容的形狀與 V18 記憶體容器；遷移測試共用其中的預期值與日期
enum FeeBackfillRecordsTestSupport {

}

// MARK: - Nested Types

extension FeeBackfillRecordsTestSupport {

    /// 訂單來源讀回的費用與接受的付款方式
    struct OrderSourceContent: Equatable, Sendable {

        /// 訂單來源的費用項目值
        let fees: [PersistedFeeItemValue]

        /// 訂單來源接受的付款方式與各自的費用
        let acceptedPaymentMethods: [PersistedAcceptedPaymentMethod]
    }

    /// 刷卡手續費項目讀回的欄位
    struct CardFeeItemContent: Equatable, Sendable {

        /// 計算方式的原始字串
        let calculation: String

        /// 尾數處理的原始字串
        let rounding: String

        /// 預設值
        let defaultValue: Decimal

        /// 是否自動帶入新訂單
        let appliesToNewOrders: Bool
    }

    /// 費用項目讀回的完整欄位
    struct FeeItemContent: Equatable, Sendable {

        /// 費用項目名稱
        let name: String

        /// 計算方式的原始字串
        let calculation: String

        /// 計算基準的原始字串
        let rateBase: String

        /// 尾數處理的原始字串
        let rounding: String

        /// 新訂單帶入的預設值
        let defaultValue: Decimal

        /// 是否自動帶入新訂單
        let appliesToNewOrders: Bool
    }

    /// 從資料庫讀回的內容，用來比對補空是否改動既有資料或多建了記錄
    struct StoreContent: Equatable, Sendable {

        /// 訂單筆數
        let orderCount: Int

        /// 以訂單識別碼為鍵的費用清單
        let feeEntriesByOrderID: [String: [PersistedFeeEntry]]

        /// 訂單來源記錄筆數
        let orderSourceCount: Int

        /// 以訂單來源名稱為鍵的設定
        let orderSources: [String: OrderSourceContent]

        /// 費用項目名稱，依名稱排序
        let feeItemNames: [String]

        /// 費用項目的完整欄位，依名稱排序
        let feeItems: [FeeItemContent]

        /// 刷卡手續費項目的欄位；沒有該項目時為 `nil`
        let cardFeeItem: CardFeeItemContent?

        /// 付款方式記錄筆數
        let paymentMethodCount: Int

        /// 以付款方式名稱為鍵的旗標
        let paymentMethodFlags: [String: PaymentMethodFlags]
    }
}

// MARK: - Internal Method

extension FeeBackfillRecordsTestSupport {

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

    /// 建立 V18 形狀的記憶體資料庫容器，建立動作經共用鎖依序執行
    ///
    /// - Returns: 使用 V18 schema 的記憶體容器，訂單與付款方式是 V18 的影子型別
    /// - Throws: 容器建立失敗時丟出 SwiftData 的錯誤
    static func makeInMemoryContainer() throws -> ModelContainer {
        let schema = Schema(versionedSchema: BuyLedgerSchemaV18.self)
        let configuration = ModelConfiguration(
            schema: schema,
            isStoredInMemoryOnly: true,
            groupContainer: .none,
            cloudKitDatabase: .none
        )
        return try TestContainerCreationLock.withLock {
            try ModelContainer(for: schema, configurations: configuration)
        }
    }
}
