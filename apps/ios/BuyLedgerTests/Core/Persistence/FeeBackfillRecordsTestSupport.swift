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

/// 費用回填測試共用的預期值、V18 資料列建立、V18 記憶體容器與讀回內容；遷移測試共用其中的預期值與日期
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

    /// 插入一筆 V18 的訂單資料列，未指定的費率為 0 且沒有費用清單
    ///
    /// - Parameters:
    ///   - id: 訂單識別碼
    ///   - date: 訂單日期
    ///   - orderSource: 訂單來源名稱，可能是空字串
    ///   - paymentMethod: 付款方式名稱，可能是空字串
    ///   - cardFeeRate: 刷卡手續費率
    ///   - platformFeeRate: 平台手續費率
    ///   - paymentFeeRate: 金流手續費率
    ///   - feeEntries: 訂單已有的費用清單，以持久層的原始字串形狀傳入
    ///   - context: 插入資料列的資料庫 `context`，呼叫端負責之後 `save()`
    static func insertOrder(
        id: String,
        date: Date,
        orderSource: String,
        paymentMethod: String,
        cardFeeRate: Decimal = 0,
        platformFeeRate: Decimal = 0,
        paymentFeeRate: Decimal = 0,
        feeEntries: [PersistedFeeEntry] = [],
        into context: ModelContext
    ) {
        context.insert(
            BuyLedgerSchemaV18.OrderRecord(
                id: id,
                customer: LedgerCustomer(name: "測試客戶", initials: "TC", tier: .regular),
                status: .confirmed,
                currency: "TWD",
                date: date,
                items: [],
                itemCost: 0,
                domesticShipping: 0,
                internationalShipping: 0,
                foreignDomesticShipping: 0,
                cardFeeRate: cardFeeRate,
                platformFeeRate: platformFeeRate,
                paymentFeeRate: paymentFeeRate,
                chargedAmount: 0,
                cardlessDeductionAmount: 0,
                cardlessSupplementAmount: 0,
                orderSource: orderSource,
                categories: [],
                paymentMethod: paymentMethod,
                notes: "",
                reconciliationStatus: "",
                campaignNames: [],
                paymentReceiptStatus: "pending",
                isCashOnDelivery: false,
                photos: [],
                mergedSourceIDs: [],
                feeEntries: feeEntries
            )
        )
    }

    /// 讀回 V18 資料庫目前的內容
    ///
    /// - Parameter context: 讀取使用的 V18 資料庫 `context`
    /// - Returns: 訂單、訂單來源、費用項目與付款方式的內容；同名記錄重複時以先讀到的為準，筆數另外記錄
    /// - Throws: 讀取資料失敗時丟出錯誤
    static func readContent(from context: ModelContext) throws -> StoreContent {
        let orders = try context.fetch(FetchDescriptor<BuyLedgerSchemaV18.OrderRecord>())
        let orderSources = try context.fetch(FetchDescriptor<OrderSourceRecord>())
        let feeItems = try context.fetch(FetchDescriptor<FeeItemRecord>())
        let paymentMethods = try context.fetch(
            FetchDescriptor<BuyLedgerSchemaV18.PaymentMethodRecord>()
        )

        let feeEntriesByOrderID = Dictionary(orders.map { ($0.id, $0.feeEntries) }) { first, _ in
            first
        }
        let orderSourcesByName = Dictionary(
            orderSources.map {
                (
                    $0.name,
                    OrderSourceContent(
                        fees: $0.fees,
                        acceptedPaymentMethods: $0.acceptedPaymentMethods
                    )
                )
            }
        ) { first, _ in
            first
        }
        let cardFeeItem = feeItems.first { $0.name == "刷卡手續費" }
        let paymentMethodFlags = Dictionary(
            paymentMethods.map {
                (
                    $0.name,
                    PaymentMethodFlags(isCardless: $0.isCardless, isBankTransfer: $0.isBankTransfer)
                )
            }
        ) { first, _ in
            first
        }
        return StoreContent(
            orderCount: orders.count,
            feeEntriesByOrderID: feeEntriesByOrderID,
            orderSourceCount: orderSources.count,
            orderSources: orderSourcesByName,
            feeItemNames: feeItems.map(\.name).sorted(),
            feeItems: feeItems.sorted { lhs, rhs in lhs.name < rhs.name }.map {
                FeeItemContent(
                    name: $0.name,
                    calculation: $0.calculation,
                    rateBase: $0.rateBase,
                    rounding: $0.rounding,
                    defaultValue: $0.defaultValue,
                    appliesToNewOrders: $0.appliesToNewOrders
                )
            },
            cardFeeItem: cardFeeItem.map {
                CardFeeItemContent(
                    calculation: $0.calculation,
                    rounding: $0.rounding,
                    defaultValue: $0.defaultValue,
                    appliesToNewOrders: $0.appliesToNewOrders
                )
            },
            paymentMethodCount: paymentMethods.count,
            paymentMethodFlags: paymentMethodFlags
        )
    }
}
