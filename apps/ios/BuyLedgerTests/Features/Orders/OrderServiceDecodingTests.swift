//
//  OrderServiceDecodingTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/9/26.
//

import Foundation
import SwiftData
import Testing

@testable import BuyLedger

/// `OrderService` 的單元測試，涵蓋讀取時收款狀態與費用快照的解碼，以及無法解碼時的錯誤回報
struct OrderServiceDecodingTests {

    // MARK: - Properties

    /// 費用快照有一個欄位的原始字串不在列舉內的四種情況，其餘欄位都是合法值
    private static let invalidFeeEntryExamples: [InvalidFeeEntryExample] = [
        InvalidFeeEntryExample(
            entry: PersistedFeeEntry(
                name: "刷卡手續費",
                calculation: "legacy-calculation",
                rateBase: "foreignCardPayment",
                rounding: "unrounded",
                value: 2,
                origin: "other"
            ),
            expectedField: "feeEntries.calculation",
            expectedRawValue: "legacy-calculation"
        ),
        InvalidFeeEntryExample(
            entry: PersistedFeeEntry(
                name: "刷卡手續費",
                calculation: "rate",
                rateBase: "legacy-rate-base",
                rounding: "unrounded",
                value: 2,
                origin: "other"
            ),
            expectedField: "feeEntries.rateBase",
            expectedRawValue: "legacy-rate-base"
        ),
        InvalidFeeEntryExample(
            entry: PersistedFeeEntry(
                name: "刷卡手續費",
                calculation: "rate",
                rateBase: "foreignCardPayment",
                rounding: "legacy-rounding",
                value: 2,
                origin: "other"
            ),
            expectedField: "feeEntries.rounding",
            expectedRawValue: "legacy-rounding"
        ),
        InvalidFeeEntryExample(
            entry: PersistedFeeEntry(
                name: "刷卡手續費",
                calculation: "rate",
                rateBase: "foreignCardPayment",
                rounding: "unrounded",
                value: 2,
                origin: ""
            ),
            expectedField: "feeEntries.origin",
            expectedRawValue: ""
        ),
    ]

    /// 驗證收款狀態無法解析時，回報讀取失敗並保留 `RecordDecodingError` 的診斷欄位
    ///
    /// - Parameter rawValue: 要寫入記錄的非法狀態字串
    /// - Throws: 測試資料寫入失敗時丟出 `.saveFailed(underlying:)`；
    ///   未取得讀取錯誤或錯誤未保留 `RecordDecodingError` 時由 `#require` 丟出測試斷言錯誤
    /// - Note: 非法狀態包含 legacy-status 與空字串，診斷欄位包含實體、識別值、欄位名與原始值
    @Test(arguments: ["legacy-status", ""])
    func fetchOrders_收款狀態無法解碼_保留診斷欄位並回報錯誤(rawValue: String) async throws {
        // Given
        let database = BuyLedgerDatabaseTestSupport.makeInMemoryDatabase()
        try await database.write { context throws(PersistenceError) in
            let record = OrderRecord(order: OrderServiceTestSupport.makeOrder(id: "order-001"))
            record.paymentReceiptStatus = rawValue
            context.insert(record)
        }
        let service = OrderServiceTestSupport.makeService(database: database)
        var actualError: PersistenceError?

        // When
        do {
            _ = try await service.fetchOrders()
        } catch {
            actualError = error
        }

        // Then
        let error = try #require(actualError)
        let actualDecodingError: RecordDecodingError?
        switch error {
        case .fetchFailed(let underlying):
            actualDecodingError = underlying as? RecordDecodingError

        case .saveFailed, .containerCreationFailed:
            actualDecodingError = nil
        }
        let decodingError = try #require(actualDecodingError)
        #expect(decodingError.entity == "OrderRecord")
        #expect(decodingError.identifier == "order-001")
        #expect(decodingError.field == "paymentReceiptStatus")
        #expect(decodingError.rawValue == rawValue)
    }

    /// 驗證費用快照有欄位的原始字串無法對應到列舉時，回報讀取失敗並保留 `RecordDecodingError` 的診斷欄位
    ///
    /// - Parameter example: 含一個非法欄位的費用快照，與預期的診斷欄位名與原始值
    /// - Throws: 測試資料寫入失敗時丟出 `.saveFailed(underlying:)`；
    ///   未取得讀取錯誤或錯誤未保留 `RecordDecodingError` 時由 `#require` 丟出測試斷言錯誤
    @Test(arguments: OrderServiceDecodingTests.invalidFeeEntryExamples)
    func fetchOrders_費用快照原始字串無法解碼_保留診斷欄位並回報錯誤(example: InvalidFeeEntryExample) async throws {
        // Given
        let database = BuyLedgerDatabaseTestSupport.makeInMemoryDatabase()
        try await database.write { context throws(PersistenceError) in
            let record = OrderRecord(order: OrderServiceTestSupport.makeOrder(id: "order-001"))
            record.feeEntries = [example.entry]
            context.insert(record)
        }
        let service = OrderServiceTestSupport.makeService(database: database)
        var actualError: PersistenceError?

        // When
        do {
            _ = try await service.fetchOrders()
        } catch {
            actualError = error
        }

        // Then
        let error = try #require(actualError)
        let actualDecodingError: RecordDecodingError?
        switch error {
        case .fetchFailed(let underlying):
            actualDecodingError = underlying as? RecordDecodingError

        case .saveFailed, .containerCreationFailed:
            actualDecodingError = nil
        }
        let decodingError = try #require(actualDecodingError)
        #expect(decodingError.entity == "OrderRecord")
        #expect(decodingError.identifier == "order-001")
        #expect(decodingError.field == example.expectedField)
        #expect(decodingError.rawValue == example.expectedRawValue)
    }

    /// 驗證收款狀態的合法 raw value (`pending`、`received`) 讀回後，還原成對應的領域值
    ///
    /// - Throws: 測試資料寫入或讀取失敗時丟出 `.saveFailed(underlying:)` 或 `.fetchFailed(underlying:)`
    @Test
    func fetchOrders_合法收款狀態值_還原相同領域值() async throws {
        // Given
        let database = BuyLedgerDatabaseTestSupport.makeInMemoryDatabase()
        try await database.write { context throws(PersistenceError) in
            let pending = OrderRecord(order: OrderServiceTestSupport.makeOrder(id: "ORDER-PENDING"))
            pending.paymentReceiptStatus = "pending"
            let received = OrderRecord(
                order: OrderServiceTestSupport.makeOrder(id: "ORDER-RECEIVED")
            )
            received.paymentReceiptStatus = "received"
            context.insert(pending)
            context.insert(received)
        }
        let service = OrderServiceTestSupport.makeService(database: database)

        // When
        let orders = try await service.fetchOrders()
        let statuses = Dictionary(
            uniqueKeysWithValues: orders.map { ($0.id, $0.paymentReceiptStatus) }
        )

        // Then
        #expect(statuses["ORDER-PENDING"] == .pending)
        #expect(statuses["ORDER-RECEIVED"] == .received)
    }
}

// MARK: - Nested Types

extension OrderServiceDecodingTests {

    /// 一筆含非法原始字串的費用快照測試資料
    struct InvalidFeeEntryExample: Sendable {

        /// 寫入記錄的費用快照，只有一個欄位的原始字串不在列舉內
        let entry: PersistedFeeEntry

        /// 預期診斷欄位記錄的欄位名稱
        let expectedField: String

        /// 預期診斷欄位記錄的原始字串
        let expectedRawValue: String
    }
}
