//
//  OrderServiceTestSupport.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/9/26.
//

import Foundation
import SwiftData

@testable import BuyLedger

/// 提供訂單測試共用的資料、Service 與持久化查詢操作
enum OrderServiceTestSupport {

}

// MARK: - Nested Types

extension OrderServiceTestSupport {

    /// 完整測試訂單的欄位版本
    enum FullFieldOrderVariant: Sendable {

        /// 欄位沿用舊資料
        case original

        /// 欄位已更新為新資料
        case updated
    }
}

// MARK: - Internal Method

extension OrderServiceTestSupport {

    /// 以單一交易預先寫入訂單與主檔記錄
    ///
    /// - Parameters:
    ///   - orders: 要先寫入的訂單
    ///   - categories: 要先寫入的類別名稱
    ///   - paymentMethods: 要先寫入的付款方式
    ///   - database: 要寫入測試資料的資料庫
    /// - Throws: 儲存失敗時丟出 `PersistenceError.saveFailed(underlying:)`
    static func seed(
        _ orders: [LedgerOrder] = [],
        categories: [String] = [],
        paymentMethods: [PaymentMethodInfo] = [],
        database: BuyLedgerDatabase
    ) async throws(PersistenceError) {
        try await database.write { context throws(PersistenceError) in
            for order in orders {
                context.insert(OrderRecord(order: order))
            }
            for name in categories {
                context.insert(CategoryRecord(name: name))
            }
            for paymentMethod in paymentMethods {
                context.insert(
                    PaymentMethodRecord(
                        name: paymentMethod.name,
                        isCardless: paymentMethod.isCardless,
                        isBankTransfer: paymentMethod.isBankTransfer
                    )
                )
            }
        }
    }

    /// 建立固定欄位的測試訂單
    ///
    /// - Parameters:
    ///   - id: 訂單識別值
    ///   - date: 訂單日期
    ///   - photos: 訂單照片
    ///   - categories: 商品類別
    ///   - paymentMethod: 付款方式
    ///   - campaignNames: 所屬開團名稱
    /// - Returns: 套用參數後的訂單，其餘欄位為固定值
    static func makeOrder(
        id: String,
        date: Date = Date(timeIntervalSince1970: 0),
        photos: [Data] = [],
        categories: [String] = [],
        paymentMethod: String = "測試付款",
        campaignNames: [String] = []
    ) -> LedgerOrder {
        LedgerOrder.fixture(
            id: id,
            date: date,
            categories: categories,
            paymentMethod: paymentMethod,
            campaignNames: campaignNames,
            photos: photos
        )
    }

    /// 建立可區分欄位變更的完整測試訂單
    ///
    /// - Parameters:
    ///   - id: 訂單識別值
    ///   - variant: 要建立的欄位版本
    ///   - photos: 要覆寫的照片；未指定時依版本使用固定照片
    /// - Returns: 對應欄位版本的完整訂單
    static func makeFullFieldOrder(
        id: String,
        variant: FullFieldOrderVariant,
        photos: [Data]? = nil
    ) -> LedgerOrder {
        switch variant {
        case .original:
            LedgerOrder.fixture(
                id: id,
                customer: LedgerCustomer(name: "初始客戶", initials: "IN", tier: .regular),
                status: .quoting,
                currency: .usd,
                date: Date(timeIntervalSince1970: 1_700_000_000),
                items: [LedgerOrderItem(id: UUID(1), name: "商品A", quantity: 2, unitPrice: 150)],
                itemCost: 1_200,
                domesticShipping: 60,
                internationalShipping: 300,
                foreignDomesticShipping: 80,
                chargedAmount: 5_000,
                cardlessDeductionAmount: 100,
                cardlessSupplementAmount: 50,
                orderSource: "蝦皮",
                categories: ["美妝"],
                paymentMethod: "信用卡",
                notes: "初次備註",
                reconciliationStatus: "待對帳",
                campaignNames: ["春季團"],
                paymentReceiptStatus: .received,
                photos: photos ?? [Data([0x01, 0x02])],
                mergedSourceIDs: ["BL-SRC-OLD"],
                feeEntries: [
                    OrderFeeEntry.fixture(
                        name: "刷卡手續費",
                        rateBase: .foreignCardPayment,
                        value: 0.02
                    ),
                    OrderFeeEntry.fixture(
                        name: "平台手續費",
                        rounding: .roundUp,
                        value: 0.05,
                        origin: .orderSource
                    ),
                    OrderFeeEntry.fixture(name: "金流手續費", value: 0.01, origin: .paymentMethod),
                ]
            )

        case .updated:
            LedgerOrder.fixture(
                id: id,
                customer: LedgerCustomer(name: "更新後客戶", initials: "UD", tier: .vip),
                status: .delivered,
                currency: .jpy,
                date: Date(timeIntervalSince1970: 1_800_000_000),
                items: [LedgerOrderItem(id: UUID(1), name: "商品B", quantity: 5, unitPrice: 300)],
                itemCost: 2_400,
                domesticShipping: 120,
                internationalShipping: 450,
                foreignDomesticShipping: 160,
                chargedAmount: 8_000,
                cardlessDeductionAmount: 200,
                cardlessSupplementAmount: 75,
                orderSource: "露天",
                categories: ["3C"],
                paymentMethod: "orders.edit.label.bankTransfer",
                notes: "更新後備註",
                reconciliationStatus: "對帳完成",
                campaignNames: ["夏季團"],
                paymentReceiptStatus: .pending,
                photos: photos ?? [Data([0x03, 0x04, 0x05])],
                mergedSourceIDs: ["BL-SRC-NEW-1", "BL-SRC-NEW-2"],
                feeEntries: [
                    OrderFeeEntry.fixture(
                        name: "刷卡手續費",
                        rateBase: .foreignCardPayment,
                        value: 0.03
                    ),
                    OrderFeeEntry.fixture(
                        name: "平台手續費",
                        rounding: .roundUp,
                        value: 0.08,
                        origin: .orderSource
                    ),
                    OrderFeeEntry.fixture(name: "金流手續費", value: 0.02, origin: .paymentMethod),
                ]
            )
        }
    }

    /// 建立會在交易主體完成後觸發真實存檔錯誤的 Service
    ///
    /// - Parameter orders: 存檔失敗前已寫入的訂單
    /// - Returns: Service 與需要在測試結束移除的暫存目錄
    /// - Throws: 暫存 fixture 建立時丟出檔案系統或 SwiftData 底層錯誤
    static func makeSaveFailingService(orders: [LedgerOrder]) throws -> (OrderService, URL) {
        let (database, directoryURL) = try makeSaveFailingDatabase(orders: orders)
        return (OrderServiceTestSupport.makeService(database: database), directoryURL)
    }

    /// 建立會在交易主體完成後觸發真實存檔錯誤的資料庫
    ///
    /// - Parameter orders: 存檔失敗前已寫入的訂單
    /// - Returns: 資料庫與需要在測試結束移除的暫存目錄
    /// - Throws: 暫存 fixture 建立時丟出檔案系統或 SwiftData 底層錯誤
    static func makeSaveFailingDatabase(
        orders: [LedgerOrder]
    ) throws -> (MockBuyLedgerDatabase, URL) {
        let fixture = try ResidueProbeModels.makeDiskFixture(orders: orders)
        let mock = MockBuyLedgerDatabase(
            database: BuyLedgerDatabaseTestSupport.makeDatabase(with: fixture)
        )
        mock.mode = .saveFailureAfterBody
        return (mock, fixture.directoryURL)
    }

    /// 以指定資料庫建立正式訂單 Service
    ///
    /// - Parameter database: Service 操作時使用的資料庫
    /// - Returns: 依注入資料庫建立的訂單 Service
    static func makeService(database: any BuyLedgerDatabaseProtocol) -> OrderService {
        .swiftData(database: database)
    }

    /// 以新讀取 context 取得指定訂單與完整照片
    ///
    /// - Parameters:
    ///   - id: 訂單識別值
    ///   - database: 要讀取的資料庫
    /// - Returns: 找到時轉成領域型別的訂單
    /// - Throws: 查詢或記錄轉換失敗時丟出 `PersistenceError.fetchFailed(underlying:)`
    static func fetchOrder(
        id: String,
        from database: any BuyLedgerDatabaseProtocol
    ) async throws(PersistenceError) -> LedgerOrder? {
        try await database.read { context throws(PersistenceError) in
            let descriptor = FetchDescriptor<OrderRecord>(
                predicate: #Predicate {
                    $0.id == id
                }
            )
            let record = try PersistenceError.mapFetch {
                try context.fetch(descriptor).first
            }
            return try record?.toDomain(includingPhotos: true)
        }
    }
}
