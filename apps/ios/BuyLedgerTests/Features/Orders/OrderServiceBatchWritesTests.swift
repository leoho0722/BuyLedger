//
//  OrderServiceBatchWritesTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/9/26.
//

import Foundation
import Testing

@testable import BuyLedger

/// `OrderService` 的單元測試，涵蓋單筆儲存與批次更新狀態，只更新指定的訂單，其餘欄位與照片保持不變
struct OrderServiceBatchWritesTests {

    // spectra-scenario: persistence-error-contract / Successful persistence behavior remains unchanged / Successful order update
    /// 驗證 `saveOrder` 更新完整欄位時，所有欄位都寫入新值，照片仍是既有的那一組
    ///
    /// - Throws: 寫入或讀取失敗時丟出 `.saveFailed(underlying:)` 或 `.fetchFailed(underlying:)`；
    ///   未讀回原訂單時由 `#require` 丟出測試斷言錯誤
    @Test
    func saveOrder_完整欄位更新_保留原有照片() async throws {
        // Given
        let database = BuyLedgerDatabaseTestSupport.makeInMemoryDatabase()
        let original = OrderServiceTestSupport.makeFullFieldOrder(
            id: "ORDER-FULL-FIELDS",
            variant: .original
        )
        try await OrderServiceTestSupport.seed([original], database: database)
        let service = OrderServiceTestSupport.makeService(database: database)
        let feeEntries = [
            OrderFeeEntry.fixture(
                name: "刷卡手續費",
                rateBase: .foreignCardPayment,
                value: Decimal.literal("0.03")
            ),
            OrderFeeEntry.fixture(
                name: "平台手續費",
                rounding: .roundUp,
                value: Decimal.literal("0.08"),
                origin: .orderSource
            ),
            OrderFeeEntry.fixture(
                name: "金流手續費",
                value: Decimal.literal("0.02"),
                origin: .paymentMethod
            ),
        ]
        let updated = LedgerOrder.fixture(
            id: original.id,
            customer: LedgerCustomer(name: "更新客戶", initials: "UP", tier: .vip),
            status: .delivered,
            currency: .jpy,
            date: Date(timeIntervalSince1970: 1_800_000_000),
            items: [LedgerOrderItem(id: UUID(1), name: "新商品", quantity: 5, unitPrice: 300)],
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
            notes: "更新備註",
            reconciliationStatus: "對帳完成",
            campaignNames: ["夏季團"],
            paymentReceiptStatus: .received,
            mergedSourceIDs: ["ORDER-SOURCE-A", "ORDER-SOURCE-B"],
            feeEntries: feeEntries
        )
        let expected = LedgerOrder.fixture(
            id: original.id,
            customer: LedgerCustomer(name: "更新客戶", initials: "UP", tier: .vip),
            status: .delivered,
            currency: .jpy,
            date: Date(timeIntervalSince1970: 1_800_000_000),
            items: [LedgerOrderItem(id: UUID(1), name: "新商品", quantity: 5, unitPrice: 300)],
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
            notes: "更新備註",
            reconciliationStatus: "對帳完成",
            campaignNames: ["夏季團"],
            paymentReceiptStatus: .received,
            photos: original.photos,
            mergedSourceIDs: ["ORDER-SOURCE-A", "ORDER-SOURCE-B"],
            feeEntries: feeEntries
        )

        // When
        try await service.saveOrder(updated, original)

        // Then
        let stored = try #require(
            try await OrderServiceTestSupport.fetchOrder(id: original.id, from: database)
        )
        #expect(
            LedgerOrder.normalizingItemIdentifiers(stored)
                == LedgerOrder.normalizingItemIdentifiers(expected)
        )
        #expect(stored.photos == original.photos)
    }

    /// 驗證 `updateStatus` 只更新指定的訂單，回傳更新後的內容，未列入的訂單狀態與照片都不變
    ///
    /// - Throws: 寫入或讀取失敗時丟出 `OrderError` 或 `.fetchFailed(underlying:)`；
    ///   未讀回更新或未指定的訂單時由 `#require` 丟出測試斷言錯誤
    @Test
    func updateStatus_部分訂單更新_不動未指定訂單() async throws {
        // Given
        let database = BuyLedgerDatabaseTestSupport.makeInMemoryDatabase()
        let target = OrderServiceTestSupport.makeOrder(
            id: "ORDER-BATCH-TARGET",
            photos: [Data([0x10])]
        )
        let unrelated = OrderServiceTestSupport.makeOrder(
            id: "ORDER-BATCH-OTHER",
            photos: [Data([0x20])]
        )
        try await OrderServiceTestSupport.seed([target, unrelated], database: database)
        let service = OrderServiceTestSupport.makeService(database: database)

        // When
        let updated = try await service.updateStatus([SeenOrder(target)], .shipping)

        // Then
        let targetAfter = try #require(
            try await OrderServiceTestSupport.fetchOrder(id: target.id, from: database)
        )
        let unrelatedAfter = try #require(
            try await OrderServiceTestSupport.fetchOrder(id: unrelated.id, from: database)
        )
        #expect(updated.map(\.id) == [target.id])
        #expect(updated.map(\.status) == [.shipping])
        #expect(targetAfter.status == .shipping)
        #expect(targetAfter.photos == target.photos)
        #expect(unrelatedAfter.status == unrelated.status)
        #expect(unrelatedAfter.photos == unrelated.photos)
    }

    // spectra-scenario: order-batch-status-update / Single persistence for a multi-order batch
    /// 驗證四筆訂單的狀態在同一次寫入內更新
    ///
    /// - Throws: 寫入或讀取失敗時丟出 `OrderError` 或 `.fetchFailed(underlying:)`
    @Test
    func updateStatus_四筆訂單_只寫入一次() async throws {
        // Given
        let database = BuyLedgerDatabaseTestSupport.makeInMemoryDatabase()
        let ids = ["ORDER-ONCE-1", "ORDER-ONCE-2", "ORDER-ONCE-3", "ORDER-ONCE-4"]
        let originals = ids.map { OrderServiceTestSupport.makeOrder(id: $0) }
        try await OrderServiceTestSupport.seed(originals, database: database)
        let recorder = OrderWriteRecordingDatabase(database)
        let service = OrderServiceTestSupport.makeService(database: recorder)

        // When
        _ = try await service.updateStatus(originals.map { SeenOrder($0) }, .purchased)

        // Then
        #expect(recorder.writeCount == 1)
        #expect(
            recorder.writes == [
                OrderWriteRecordingDatabase.Write(
                    insertedOrderIDs: [],
                    updatedOrderIDs: ids,
                    deletedOrderIDs: []
                ),
            ]
        )
        let stored = try await service.fetchOrders()
        #expect(stored.map(\.status) == Array(repeating: OrderStatus.purchased, count: 4))
    }

    // spectra-scenario: order-batch-status-update / Failed batch changes nothing
    /// 驗證批次更新儲存失敗時丟出 `.storage(.saveFailed)`，四筆訂單都維持原本的狀態
    ///
    /// - Throws: fixture 建立或讀取失敗時丟出底層錯誤；未捕捉到寫入錯誤時由 `#require` 丟出
    ///   測試斷言錯誤
    @Test
    func updateStatus_儲存失敗_全部訂單維持原狀() async throws {
        // Given
        let originals = (1...4).map {
            OrderServiceTestSupport.makeOrder(id: "ORDER-BATCH-FAIL-\($0)")
        }
        let (service, directoryURL) = try OrderServiceTestSupport.makeSaveFailingService(
            orders: originals
        )
        defer {
            BuyLedgerDatabaseTestSupport.removeTemporaryDirectory(at: directoryURL)
        }
        var actualError: OrderError?

        // When
        do {
            _ = try await service.updateStatus(originals.map { SeenOrder($0) }, .purchased)
        } catch {
            actualError = error
        }

        // Then
        let error = try #require(actualError)
        #expect(error.resultCode == "saveFailed")
        let stored = try await service.fetchOrders()
        #expect(stored.count == 4)
        #expect(stored.allSatisfy { $0.status == .confirmed })
    }

    /// 驗證寫回整批訂單時儲存失敗，兩筆既有訂單維持原樣，新的訂單也沒有留下
    ///
    /// - Throws: fixture 建立或讀取失敗時丟出底層錯誤；未捕捉到寫入錯誤時由 `#require` 丟出
    ///   測試斷言錯誤
    @Test
    func saveCommittedOrders_儲存失敗_全部訂單維持原狀() async throws {
        // Given
        let originals = (1...2).map {
            OrderServiceTestSupport.makeOrder(id: "ORDER-COMMITTED-FAIL-\($0)")
        }
        let added = OrderServiceTestSupport.makeOrder(id: "ORDER-COMMITTED-FAIL-3")
        let (database, directoryURL) = try OrderServiceTestSupport.makeSaveFailingDatabase(
            orders: originals
        )
        defer {
            BuyLedgerDatabaseTestSupport.removeTemporaryDirectory(at: directoryURL)
        }
        let committed = originals.map { $0.withStatus(.purchased) } + [added]
        var actualError: PersistenceError?

        // When
        do {
            try await OrderService.saveCommittedOrders(committed, database: database)
        } catch {
            actualError = error
        }

        // Then
        let error = try #require(actualError)
        #expect(error.resultCode == "saveFailed")
        let stored = try await OrderServiceTestSupport.makeService(database: database).fetchOrders()
        #expect(stored.map(\.id).sorted() == originals.map(\.id))
        #expect(stored.allSatisfy { $0.status == .confirmed })
    }

    // spectra-scenario: order-batch-status-update / A selected order was deleted in the meantime
    /// 驗證批次中已經刪除的訂單略過且不重新插入，其餘三筆照常更新，不丟出錯誤
    ///
    /// - Throws: 寫入或讀取失敗時丟出 `OrderError` 或 `.fetchFailed(underlying:)`
    @Test
    func updateStatus_批次含已刪除的訂單_略過並更新其餘() async throws {
        // Given
        let database = BuyLedgerDatabaseTestSupport.makeInMemoryDatabase()
        let originals = (1...4).map {
            OrderServiceTestSupport.makeOrder(
                id: "ORDER-BATCH-GONE-\($0)",
                photos: [Data([UInt8($0)])]
            )
        }
        try await OrderServiceTestSupport.seed(originals, database: database)
        let service = OrderServiceTestSupport.makeService(database: database)
        try await service.removeOrder(originals[1].id)
        let remaining = [originals[0], originals[2], originals[3]]

        // When
        let updated = try await service.updateStatus(originals.map { SeenOrder($0) }, .purchased)

        // Then
        #expect(updated.map(\.id) == remaining.map(\.id))
        let stored = try await service.fetchOrders()
        #expect(stored.map(\.id).sorted() == remaining.map(\.id))
        #expect(stored.allSatisfy { $0.status == .purchased })
        for order in remaining {
            #expect(try await service.fetchOrderPhotos(order.id) == order.photos)
        }
    }

    /// 驗證 500 筆既有訂單中只有三筆經 `updateStatus` 改為 `confirmed`，其餘 497 筆維持 `quoting`，並每 25 筆抽樣一筆確認照片完整
    ///
    /// - Throws: 寫入或讀取失敗時丟出 `OrderError` 或 `.fetchFailed(underlying:)`；
    ///   未讀回指定訂單或照片抽樣訂單時由 `#require` 丟出測試斷言錯誤
    @Test
    func updateStatus_大型批次只指定三筆_完整保留其餘狀態並抽樣照片() async throws {
        // Given
        let database = BuyLedgerDatabaseTestSupport.makeInMemoryDatabase()
        let service = OrderServiceTestSupport.makeService(database: database)
        let photo = Data([0xFF, 0xD8, 0xFF, 0xE0, 0x41])
        let originals = (0..<500).map {
            LedgerOrder.fixture(
                id: String(format: "ORDER-LARGE-%03d", $0),
                status: .quoting,
                photos: [photo]
            )
        }
        try await OrderServiceTestSupport.seed(originals, database: database)
        let targetIDs = ["ORDER-LARGE-010", "ORDER-LARGE-250", "ORDER-LARGE-499"]
        let targets = targetIDs.map { SeenOrder(id: $0, status: .quoting) }

        // When
        let updatedOrders = try await service.updateStatus(targets, .confirmed)

        // Then
        #expect(updatedOrders.map(\.id) == targetIDs)
        let stored = try await service.fetchOrders()
        #expect(stored.count == 500)
        for id in targetIDs {
            let updated = try #require(stored.first { $0.id == id })
            #expect(updated.status == .confirmed)
            #expect(try await service.fetchOrderPhotos(id) == [photo])
        }
        let untouchedIDs = originals.map(\.id).filter { !targetIDs.contains($0) }
        let storedUntouched = stored.filter { !targetIDs.contains($0.id) }
        #expect(storedUntouched.count == 497)
        for untouched in storedUntouched {
            #expect(untouched.status == .quoting)
        }
        for index in stride(from: 0, to: untouchedIDs.count, by: 25) {
            let id = untouchedIDs[index]
            let untouched = try #require(
                try await OrderServiceTestSupport.fetchOrder(id: id, from: database)
            )
            #expect(untouched.photos == [photo])
        }
    }

    /// 驗證 300 筆既有訂單經 `updateStatus` 一次批次更新後，每筆狀態都變為 `confirmed`，總筆數仍為 300
    ///
    /// - Throws: 資料庫寫入或讀取失敗時丟出 `OrderError` 或 `.fetchFailed(underlying:)`
    @Test
    func updateStatus_三百筆既有訂單_全部改為已確認() async throws {
        // Given
        let database = BuyLedgerDatabaseTestSupport.makeInMemoryDatabase()
        let service = OrderServiceTestSupport.makeService(database: database)
        let seeded = (0..<300).map {
            LedgerOrder.fixture(id: String(format: "BL-LARGEBATCH-%03d", $0), status: .quoting)
        }
        try await OrderServiceTestSupport.seed(seeded, database: database)

        // When
        let updated = try await service.updateStatus(seeded.map { SeenOrder($0) }, .confirmed)

        // Then
        #expect(updated.count == 300)
        let stored = try await service.fetchOrders()
        #expect(stored.count == 300)
        #expect(stored.allSatisfy { $0.status == .confirmed })
    }

    /// 驗證 `createOrder` 建立含多張大型照片的訂單時，每張照片的位元組都原樣保存，讀回順序與送入時相同
    ///
    /// - Throws: 建立時以 `OrderError` 丟出 `.identifierCollision(id:)`、
    ///   `.storage(.fetchFailed(underlying:))` 或
    ///   `.storage(.saveFailed(underlying:))`；讀取照片失敗時丟出 `.fetchFailed(underlying:)`
    @Test
    func createOrder_多張大型照片_保存每張照片位元組() async throws {
        // Given
        let service = OrderServiceTestSupport.makeService(
            database: BuyLedgerDatabaseTestSupport.makeInMemoryDatabase()
        )
        let tags: [UInt8] = [0xA1, 0xB2, 0xC3]
        let photos = tags.map { tag in
            var bytes = [UInt8](repeating: tag, count: 300_000)
            bytes[0] = 0xFF
            bytes[1] = 0xD8
            bytes[2] = 0xFF
            return Data(bytes)
        }
        let order = OrderServiceTestSupport.makeOrder(id: "ORDER-LARGE-PHOTOS", photos: photos)

        // When
        try await service.createOrder(order)

        // Then
        #expect(try await service.fetchOrderPhotos(order.id) == photos)
    }

    /// 驗證 `updateStatus` 傳入空陣列時不丟出錯誤，既有訂單的欄位與照片都不變
    ///
    /// - Throws: 寫入或讀取失敗時丟出 `OrderError` 或 `.fetchFailed(underlying:)`；
    ///   未讀回原訂單時由 `#require` 丟出測試斷言錯誤
    @Test
    func updateStatus_輸入為空_不改變既有訂單() async throws {
        // Given
        let database = BuyLedgerDatabaseTestSupport.makeInMemoryDatabase()
        let original = OrderServiceTestSupport.makeFullFieldOrder(
            id: "ORDER-BATCH-EMPTY",
            variant: .original
        )
        try await OrderServiceTestSupport.seed([original], database: database)
        let service = OrderServiceTestSupport.makeService(database: database)

        // When
        let updated = try await service.updateStatus([], .confirmed)

        // Then
        #expect(updated.isEmpty)
        let storedOrders = try await service.fetchOrders()
        #expect(storedOrders.count == 1)
        let stored = try #require(
            try await OrderServiceTestSupport.fetchOrder(id: original.id, from: database)
        )
        #expect(
            LedgerOrder.normalizingItemIdentifiers(stored)
                == LedgerOrder.normalizingItemIdentifiers(original)
        )
    }
}
