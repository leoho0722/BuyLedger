//
//  LegacyOrderReaderTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import Foundation
import SwiftData
import Testing

@testable import BuyLedger

/// 讀取 SwiftData 訂單的單元測試，涵蓋收款狀態與費用快照的解碼、排序，以及讀取失敗的錯誤型別
struct LegacyOrderReaderTests {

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

    // spectra-scenario: persistence-error-contract / An unknown payment receipt status fails the read
    // spectra-scenario: persistence-error-contract / An unknown payment receipt status fails the read / Order row with a retired status string
    // spectra-scenario: persistence-error-contract / Known raw values convert unchanged / conversion outcome by stored raw value
    /// 驗證收款狀態無法解析時，回報讀取失敗並保留 `RecordDecodingError` 的診斷欄位
    ///
    /// - Parameter rawValue: 要寫入記錄的非法狀態字串
    /// - Throws: 測試資料寫入失敗時丟出 `.saveFailed(underlying:)`；
    ///   未取得讀取錯誤或錯誤未保留 `RecordDecodingError` 時由 `#require` 丟出測試斷言錯誤
    /// - Note: 非法狀態包含 legacy-status 與空字串，診斷欄位包含實體、識別值、欄位名與原始值
    @Test(arguments: ["legacy-status", ""])
    func fetchOrders_收款狀態無法解碼_保留診斷欄位並回報錯誤(rawValue: String) async throws {
        // Given
        let database = BuyLedgerDatabaseTestSupport().makeInMemoryDatabase()
        try await database.write { context throws(PersistenceError) in
            let record = OrderRecord(order: OrderTestSupport().makeOrder(id: "order-001"))
            record.paymentReceiptStatus = rawValue
            context.insert(record)
        }
        let reader = LegacyOrderReader(database: database)
        var actualError: PersistenceError?

        // When
        do {
            _ = try await reader.fetchOrders()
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
    @Test(arguments: LegacyOrderReaderTests.invalidFeeEntryExamples)
    func fetchOrders_費用快照原始字串無法解碼_保留診斷欄位並回報錯誤(example: InvalidFeeEntryExample) async throws {
        // Given
        let database = BuyLedgerDatabaseTestSupport().makeInMemoryDatabase()
        try await database.write { context throws(PersistenceError) in
            let record = OrderRecord(order: OrderTestSupport().makeOrder(id: "order-001"))
            record.feeEntries = [example.entry]
            context.insert(record)
        }
        let reader = LegacyOrderReader(database: database)
        var actualError: PersistenceError?

        // When
        do {
            _ = try await reader.fetchOrders()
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

    // spectra-scenario: persistence-error-contract / Known raw values convert unchanged
    // spectra-scenario: persistence-error-contract / Known raw values convert unchanged / conversion outcome by stored raw value
    /// 驗證收款狀態的合法 raw value (`pending`、`received`) 讀回後，還原成對應的領域值
    ///
    /// - Throws: 測試資料寫入或讀取失敗時丟出 `.saveFailed(underlying:)` 或 `.fetchFailed(underlying:)`
    @Test
    func fetchOrders_合法收款狀態值_還原相同領域值() async throws {
        // Given
        let database = BuyLedgerDatabaseTestSupport().makeInMemoryDatabase()
        try await database.write { context throws(PersistenceError) in
            let pending = OrderRecord(order: OrderTestSupport().makeOrder(id: "ORDER-PENDING"))
            pending.paymentReceiptStatus = "pending"
            let received = OrderRecord(
                order: OrderTestSupport().makeOrder(id: "ORDER-RECEIVED")
            )
            received.paymentReceiptStatus = "received"
            context.insert(pending)
            context.insert(received)
        }
        let reader = LegacyOrderReader(database: database)

        // When
        let orders = try await reader.fetchOrders()
        let statuses = Dictionary(
            uniqueKeysWithValues: orders.map { ($0.id, $0.paymentReceiptStatus) }
        )

        // Then
        #expect(statuses["ORDER-PENDING"] == .pending)
        #expect(statuses["ORDER-RECEIVED"] == .received)
    }

    /// 驗證資料庫沒有任何訂單時，`fetchOrders` 回傳空清單，不丟出錯誤
    ///
    /// - Throws: 資料庫讀取失敗時丟出 `.fetchFailed(underlying:)`
    @Test
    func fetchOrders_全新資料庫_回傳空清單() async throws {
        // Given
        let reader = LegacyOrderReader(
            database: BuyLedgerDatabaseTestSupport().makeInMemoryDatabase()
        )

        // When
        let orders = try await reader.fetchOrders()

        // Then
        #expect(orders.isEmpty)
    }

    /// 驗證多筆訂單依日期由新到舊排列，排序與識別值的字典序無關 (字典序最後的 ORDER-Z 最新，排第一)
    ///
    /// - Throws: 測試資料寫入失敗時丟出 `.saveFailed(underlying:)`；資料庫讀取失敗時丟出
    ///   `.fetchFailed(underlying:)`
    @Test
    func fetchOrders_多筆訂單_依日期由新到舊排序() async throws {
        // Given
        let database = BuyLedgerDatabaseTestSupport().makeInMemoryDatabase()
        let older = OrderTestSupport().makeOrder(
            id: "ORDER-OLDER",
            date: Date(timeIntervalSince1970: 1)
        )
        let newer = OrderTestSupport().makeOrder(
            id: "ORDER-NEWER",
            date: Date(timeIntervalSince1970: 2)
        )
        let alphabeticallyLastNewest = OrderTestSupport().makeOrder(
            id: "ORDER-Z",
            date: Date(timeIntervalSince1970: 3)
        )
        try await LegacyStoreTestWriter(database: database).putOrders([
            older,
            newer,
            alphabeticallyLastNewest,
        ])
        let reader = LegacyOrderReader(database: database)

        // When
        let orders = try await reader.fetchOrders()

        // Then
        #expect(orders.map(\.id) == ["ORDER-Z", "ORDER-NEWER", "ORDER-OLDER"])
    }

    // spectra-scenario: ledger-read-order / Orders with the same date
    /// 驗證日期相同的訂單依編號的位元組順序排列，大寫在小寫之前、數字不依數值比較，日期較新的訂單仍排在最前
    ///
    /// - Throws: 測試資料寫入失敗時丟出 `.saveFailed(underlying:)`；資料庫讀取失敗時丟出
    ///   `.fetchFailed(underlying:)`
    @Test
    func fetchOrders_日期相同_依編號排列() async throws {
        // Given
        let database = BuyLedgerDatabaseTestSupport().makeInMemoryDatabase()
        let sameDateOrders = ["b", "A", "a10", "a2"].map {
            OrderTestSupport().makeOrder(id: $0, date: Date(timeIntervalSince1970: 1))
        }
        let laterOrder = OrderTestSupport().makeOrder(
            id: "z",
            date: Date(timeIntervalSince1970: 2)
        )
        try await LegacyStoreTestWriter(database: database)
            .putOrders(sameDateOrders + [laterOrder])
        let reader = LegacyOrderReader(database: database)

        // When
        let orders = try await reader.fetchOrders()

        // Then
        #expect(orders.map(\.id) == ["z", "A", "a10", "a2", "b"])
    }

    // spectra-scenario: order-photo-attachments / Collection read carries no photo bytes
    /// 驗證讀取訂單清單時不載入照片位元組，`photos` 為空陣列
    ///
    /// - Throws: 測試資料寫入失敗時丟出 `.saveFailed(underlying:)`；資料庫讀取失敗時丟出
    ///   `.fetchFailed(underlying:)`；未讀回訂單時由 `#require` 丟出測試斷言錯誤
    @Test
    func fetchOrders_讀取清單_不載入照片位元組() async throws {
        // Given
        let database = BuyLedgerDatabaseTestSupport().makeInMemoryDatabase()
        try await LegacyStoreTestWriter(database: database).putOrders([
            OrderTestSupport().makeOrder(id: "ORDER-PHOTO", photos: [Data([0x01, 0x02])]),
        ])
        let reader = LegacyOrderReader(database: database)

        // When
        let orders = try await reader.fetchOrders()

        // Then
        #expect(orders.count == 1)
        let first = try #require(orders.first)
        #expect(first.photos.isEmpty)
    }

    // spectra-scenario: persistence-error-contract / A persistence-only service exposes the persistence error type
    // spectra-scenario: persistence-error-contract / A persistence-only service exposes the persistence error type / Fetching orders from SwiftData
    // spectra-scenario: persistence-error-contract / A fetch failure is classified as a fetch failure
    // spectra-scenario: persistence-error-contract / A fetch failure is classified as a fetch failure / Fetching an unreadable store
    /// 驗證資料庫讀取失敗時，`fetchOrders` 以共用的 `PersistenceError.fetchFailed` 丟出，底層錯誤的網域、代碼與說明原樣保留，且只讀取一次
    ///
    /// - Throws: 未取得讀取錯誤或錯誤不是 `.fetchFailed(underlying:)` 時由 `#require` 丟出測試斷言錯誤
    @Test
    func fetchOrders_資料庫讀取失敗_保留持久化錯誤型別() async throws {
        // Given
        let mock = MockBuyLedgerDatabase(
            database: BuyLedgerDatabaseTestSupport().makeInMemoryDatabase()
        )
        let injectedError = NSError(
            domain: "com.leoho.BuyLedger.order-read-test",
            code: 7,
            userInfo: [NSLocalizedDescriptionKey: "read failure"]
        )
        mock.mode = .readFailure(
            call: 1,
            error: PersistenceError.fetchFailed(underlying: injectedError)
        )
        let reader = LegacyOrderReader(database: mock)
        var actualError: PersistenceError?

        // When
        do {
            _ = try await reader.fetchOrders()
        } catch {
            actualError = error
        }

        // Then
        let error = try #require(actualError)
        let actualFetchFailure: (any Error)?
        switch error {
        case .fetchFailed(let underlying):
            actualFetchFailure = underlying

        case .saveFailed, .containerCreationFailed:
            actualFetchFailure = nil
        }
        let fetchFailure = try #require(actualFetchFailure) as NSError
        #expect(fetchFailure.domain == "com.leoho.BuyLedger.order-read-test")
        #expect(fetchFailure.code == 7)
        #expect(fetchFailure.localizedDescription == "read failure")
        #expect(mock.readCallCount == 1)
    }
}

// MARK: - Nested Types

extension LegacyOrderReaderTests {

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
