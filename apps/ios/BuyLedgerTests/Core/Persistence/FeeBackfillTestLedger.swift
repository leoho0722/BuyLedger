//
//  FeeBackfillTestLedger.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/30.
//

import Foundation
import SwiftData

@testable import BuyLedger

/// 費用回填測試讀寫的 V18 帳本
struct FeeBackfillTestLedger {

    // MARK: - Properties

    /// 讀寫使用的 V18 資料庫 `context`
    private let context: ModelContext

    // MARK: - Init

    /// 指定讀寫的對象
    ///
    /// - Parameter context: 讀寫使用的 V18 資料庫 `context`
    init(context: ModelContext) {
        self.context = context
    }
}

// MARK: - Internal Method

extension FeeBackfillTestLedger {

    /// 插入一筆 V18 的訂單資料列，未指定的費率為 0 且沒有費用清單；呼叫端負責之後 `save()`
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
    func insertOrder(
        id: String,
        date: Date,
        orderSource: String,
        paymentMethod: String,
        cardFeeRate: Decimal = 0,
        platformFeeRate: Decimal = 0,
        paymentFeeRate: Decimal = 0,
        feeEntries: [PersistedFeeEntry] = []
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
    /// - Returns: 訂單、訂單來源、費用項目與付款方式的內容；同名記錄重複時以先讀到的為準，筆數另外記錄
    /// - Throws: 讀取資料失敗時丟出錯誤
    func readContent() throws -> FeeBackfillRecordsTestSupport.StoreContent {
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
                    FeeBackfillRecordsTestSupport.OrderSourceContent(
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
        return FeeBackfillRecordsTestSupport.StoreContent(
            orderCount: orders.count,
            feeEntriesByOrderID: feeEntriesByOrderID,
            orderSourceCount: orderSources.count,
            orderSources: orderSourcesByName,
            feeItemNames: feeItems.map(\.name).sorted(),
            feeItems: feeItems.sorted { lhs, rhs in lhs.name < rhs.name }.map {
                FeeBackfillRecordsTestSupport.FeeItemContent(
                    name: $0.name,
                    calculation: $0.calculation,
                    rateBase: $0.rateBase,
                    rounding: $0.rounding,
                    defaultValue: $0.defaultValue,
                    appliesToNewOrders: $0.appliesToNewOrders
                )
            },
            cardFeeItem: cardFeeItem.map {
                FeeBackfillRecordsTestSupport.CardFeeItemContent(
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
