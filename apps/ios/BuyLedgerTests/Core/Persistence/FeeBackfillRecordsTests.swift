//
//  FeeBackfillRecordsTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/11/18.
//

import Foundation
import SwiftData
import Testing

@testable import BuyLedger

/// `FeeBackfillRecords` 的單元測試，涵蓋只補空地寫回：已有的費用清單、訂單來源設定與主檔記錄不被覆寫，重複執行結果不變
struct FeeBackfillRecordsTests {

    /// 驗證已有費用清單的訂單、已有設定的訂單來源與已存在的主檔記錄維持原樣，只有空的部分被補上
    ///
    /// - Throws: 讀取或寫入資料失敗時丟出錯誤
    @Test
    func fillMissing_資料庫已有部分資料_只補空的部分不覆寫既有內容() throws {
        // Given
        let customFeeEntry = PersistedFeeEntry(
            name: "運費補貼",
            calculation: "fixedAmount",
            rateBase: "chargedAmount",
            rounding: "unrounded",
            value: 20,
            origin: "other"
        )
        let existingCardFeeItem = CardFeeItemContent(
            calculation: "fixedAmount",
            rounding: "roundDown",
            defaultValue: 30,
            appliesToNewOrders: false
        )
        let existingCardlessFlags = PaymentMethodFlags(
            isCardless: true,
            isBankTransfer: false,
            isCashOnDelivery: false
        )
        let container = try makePartlyFilledContainer()
        let context = ModelContext(container)

        // When
        try FeeBackfillRecords.fillMissing(in: context)
        try context.save()

        // Then
        let content = try readContent(from: context)
        #expect(
            content.feeEntriesByOrderID == [
                "WITH-FEES": [customFeeEntry],
                "WITHOUT-FEES": [
                    FeeBackfillTestSupport.cardFeeEntry("0.01"),
                    FeeBackfillTestSupport.platformFeeEntry("0.04"),
                    FeeBackfillTestSupport.paymentFeeEntry("0.03"),
                ],
            ]
        )
        #expect(
            content.orderSources == [
                "蝦皮": OrderSourceContent(
                    fees: [FeeBackfillTestSupport.platformFeeValue("0.07")],
                    acceptedPaymentMethods: [
                        PersistedAcceptedPaymentMethod(
                            paymentMethodName: "銀行轉帳",
                            fees: [FeeBackfillTestSupport.paymentFeeValue("0.01")]
                        ),
                    ]
                ),
                "IG": OrderSourceContent(
                    fees: [FeeBackfillTestSupport.platformFeeValue("0.04")],
                    acceptedPaymentMethods: [
                        PersistedAcceptedPaymentMethod(
                            paymentMethodName: "銀行轉帳",
                            fees: [FeeBackfillTestSupport.paymentFeeValue("0.03")]
                        ),
                    ]
                ),
            ]
        )
        #expect(content.feeItemNames == ["刷卡手續費", "平台手續費", "金流手續費"])
        #expect(content.cardFeeItem == existingCardFeeItem)
        #expect(
            content.paymentMethodFlags == [
                "信用卡": existingCardlessFlags,
                "銀行轉帳": PaymentMethodFlags.none,
            ]
        )
    }

    /// 驗證補空後再執行一次，各表筆數與每筆內容都和第一次執行後相同
    ///
    /// - Throws: 讀取或寫入資料失敗時丟出錯誤
    @Test
    func fillMissing_連續執行兩次_第二次的筆數與內容不變() throws {
        // Given
        let container = try makePartlyFilledContainer()
        let context = ModelContext(container)
        try FeeBackfillRecords.fillMissing(in: context)
        try context.save()
        let afterFirstRun = try readContent(from: context)

        // When
        try FeeBackfillRecords.fillMissing(in: context)
        try context.save()

        // Then
        let afterSecondRun = try readContent(from: context)
        #expect(afterSecondRun == afterFirstRun)
        #expect(afterSecondRun.orderCount == 2)
        #expect(afterSecondRun.orderSourceCount == 2)
        #expect(afterSecondRun.feeItemNames.count == 3)
        #expect(afterSecondRun.paymentMethodCount == 2)
    }
}

// MARK: - Nested Types

extension FeeBackfillRecordsTests {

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

        /// 刷卡手續費項目的欄位；沒有該項目時為 `nil`
        let cardFeeItem: CardFeeItemContent?

        /// 付款方式記錄筆數
        let paymentMethodCount: Int

        /// 以付款方式名稱為鍵的旗標
        let paymentMethodFlags: [String: PaymentMethodFlags]
    }
}

// MARK: - Private Method

private extension FeeBackfillRecordsTests {

    /// 建立已經部分填好的記憶體資料庫
    ///
    /// - Returns: 含兩張訂單、訂單來源、費用項目與付款方式主檔的容器
    /// - Throws: 資料寫入失敗時丟出錯誤
    /// - Note: 訂單 WITH-FEES 已有費用清單，蝦皮已有設定，刷卡手續費與信用卡已在主檔；
    ///   訂單 WITHOUT-FEES 沒有費用清單，IG 的設定是空的，平台與金流手續費、銀行轉帳都還不在主檔
    func makePartlyFilledContainer() throws -> ModelContainer {
        let container = TestContainerCreationLock.withLock {
            PersistenceContainer.makeInMemory(for: .testing)
        }
        let context = ModelContext(container)

        context.insert(
            OrderRecord(
                order: LedgerOrder.fixture(
                    id: "WITH-FEES",
                    date: FeeBackfillTestSupport.date(year: 2026, month: 5, day: 1),
                    cardFeeRate: Decimal.literal("0.015"),
                    platformFeeRate: Decimal.literal("0.05"),
                    paymentFeeRate: Decimal.literal("0.02"),
                    orderSource: "蝦皮",
                    paymentMethod: "信用卡",
                    feeEntries: [
                        OrderFeeEntry(
                            name: "運費補貼",
                            calculation: .fixedAmount,
                            rateBase: .chargedAmount,
                            rounding: .unrounded,
                            value: 20,
                            origin: .other
                        ),
                    ]
                )
            )
        )
        context.insert(
            OrderRecord(
                order: LedgerOrder.fixture(
                    id: "WITHOUT-FEES",
                    date: FeeBackfillTestSupport.date(year: 2026, month: 6, day: 1),
                    cardFeeRate: Decimal.literal("0.01"),
                    platformFeeRate: Decimal.literal("0.04"),
                    paymentFeeRate: Decimal.literal("0.03"),
                    orderSource: "IG",
                    paymentMethod: "銀行轉帳"
                )
            )
        )

        let shopee = OrderSourceRecord(name: "蝦皮")
        shopee.fees = [FeeBackfillTestSupport.platformFeeValue("0.07")]
        shopee.acceptedPaymentMethods = [
            PersistedAcceptedPaymentMethod(
                paymentMethodName: "銀行轉帳",
                fees: [FeeBackfillTestSupport.paymentFeeValue("0.01")]
            ),
        ]
        context.insert(shopee)
        context.insert(OrderSourceRecord(name: "IG"))

        context.insert(
            FeeItemRecord(
                name: "刷卡手續費",
                calculation: "fixedAmount",
                rateBase: "foreignCardPayment",
                rounding: "roundDown",
                defaultValue: 30,
                appliesToNewOrders: false
            )
        )
        context.insert(PaymentMethodRecord(name: "信用卡", isCardless: true))
        try context.save()
        return container
    }

    /// 讀回資料庫目前的內容
    ///
    /// - Parameter context: 讀取使用的資料庫 `context`
    /// - Returns: 訂單、訂單來源、費用項目與付款方式的內容；同名記錄重複時以先讀到的為準，筆數另外記錄
    /// - Throws: 讀取資料失敗時丟出錯誤
    func readContent(from context: ModelContext) throws -> StoreContent {
        let orders = try context.fetch(FetchDescriptor<OrderRecord>())
        let orderSources = try context.fetch(FetchDescriptor<OrderSourceRecord>())
        let feeItems = try context.fetch(FetchDescriptor<FeeItemRecord>())
        let paymentMethods = try context.fetch(FetchDescriptor<PaymentMethodRecord>())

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
            paymentMethods.map { ($0.name, $0.flags) }
        ) { first, _ in
            first
        }
        return StoreContent(
            orderCount: orders.count,
            feeEntriesByOrderID: feeEntriesByOrderID,
            orderSourceCount: orderSources.count,
            orderSources: orderSourcesByName,
            feeItemNames: feeItems.map(\.name).sorted(),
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
