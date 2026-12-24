//
//  SharedOrderAdapterTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/24.
//

import BuyLedgerShared
import BuyLedgerSharedData
import ComposableArchitecture
import Foundation
import Testing

@testable import BuyLedger

/// `SharedOrderAdapter` 的單元測試，使用真的共用資料庫
struct SharedOrderAdapterTests {

    /// 驗證新增的訂單讀回來每個欄位都相同，照片依序讀回
    ///
    /// - Throws: 建立或使用共用資料庫失敗時丟出錯誤
    @Test
    func createOrder_完整欄位的訂單_讀回相同的內容與照片() async throws {
        try await withService { service in
            // Given
            let photos = [Data([1]), Data([2, 3]), Data([1])]
            let original = OrderServiceTestSupport.makeFullFieldOrder(
                id: "A1",
                variant: .original,
                photos: photos
            )
            let updated = OrderServiceTestSupport.makeFullFieldOrder(
                id: "A2",
                variant: .updated,
                photos: []
            )

            // When
            try await service.createOrder(original)
            try await service.createOrder(updated)

            // Then
            let orders = try await service.fetchOrders()
            let expectedOrders = [
                updated,
                OrderServiceTestSupport.makeFullFieldOrder(id: "A1", variant: .original, photos: []),
            ]
            #expect(
                orders.map(LedgerOrder.normalizingItemIdentifiers)
                    == expectedOrders.map(LedgerOrder.normalizingItemIdentifiers)
            )
            #expect(orders.flatMap(\.items).map(\.id) == (updated.items + original.items).map(\.id))
            #expect(try await service.fetchOrderPhotos("A1") == photos)
            #expect(try await service.fetchOrderPhotos("A2") == [])
            #expect(try await service.fetchOrderPhotos("不存在") == [])
        }
    }

    /// 驗證編號已存在時丟出編號衝突，不改變既有的訂單，也不留下照片暫存檔
    ///
    /// - Parameter insertion: 新增訂單的操作
    /// - Throws: 建立或使用共用資料庫失敗時丟出錯誤
    @Test(arguments: Insertion.allCases)
    func insert_編號已存在_丟出編號衝突(insertion: Insertion) async throws {
        try await withService { service, stagingDirectory in
            // Given
            let existing = OrderServiceTestSupport.makeFullFieldOrder(
                id: "A1",
                variant: .original,
                photos: []
            )
            let conflicting = OrderServiceTestSupport.makeFullFieldOrder(
                id: "A1",
                variant: .updated
            )
            try await service.createOrder(existing)

            // When
            let error = await #expect(throws: OrderError.self) {
                try await insertion.perform(conflicting, with: service)
            }

            // Then
            guard case .identifierCollision(let id) = error else {
                Issue.record("預期編號衝突，實際是 \(String(describing: error))")
                return
            }
            #expect(id == "A1")
            #expect(try await service.fetchOrders() == [existing])
            #expect(try fileNames(in: stagingDirectory) == [])
        }
    }

    /// 驗證更新既有訂單時保留原本的照片，還沒有的訂單連同照片新增
    ///
    /// - Throws: 建立或使用共用資料庫失敗時丟出錯誤
    @Test
    func saveOrder_已存在與不存在的訂單_只有新增時寫入照片() async throws {
        try await withService { service, stagingDirectory in
            // Given
            try await service.createOrder(
                OrderServiceTestSupport.makeOrder(id: "A1", photos: [Data([1])])
            )

            // When
            try await service.saveOrder(
                OrderServiceTestSupport.makeOrder(
                    id: "A1",
                    photos: [Data([9])],
                    paymentMethod: "轉帳"
                )
            )
            try await service.saveOrders([
                OrderServiceTestSupport.makeOrder(id: "A2", photos: [Data([2])]),
                OrderServiceTestSupport.makeOrder(id: "A3", photos: [Data([3]), Data([4])]),
            ])
            try await service.saveOrders([])

            // Then
            let orders = try await service.fetchOrders()
            #expect(orders.map(\.id) == ["A1", "A2", "A3"])
            #expect(orders.map(\.paymentMethod) == ["轉帳", "測試付款", "測試付款"])
            #expect(try await service.fetchOrderPhotos("A1") == [Data([1])])
            #expect(try await service.fetchOrderPhotos("A2") == [Data([2])])
            #expect(try await service.fetchOrderPhotos("A3") == [Data([3]), Data([4])])
            #expect(try fileNames(in: stagingDirectory) == [])
        }
    }

    /// 驗證取代照片時整份換成傳入的照片
    ///
    /// - Throws: 建立或使用共用資料庫失敗時丟出錯誤
    @Test
    func saveOrderPersistingPhotos_已有照片_換成傳入的照片() async throws {
        try await withService { service in
            // Given
            try await service.createOrder(
                OrderServiceTestSupport.makeOrder(id: "A1", photos: [Data([1]), Data([2])])
            )

            // When
            try await service.saveOrderPersistingPhotos(
                OrderServiceTestSupport.makeOrder(id: "A1", photos: [Data([2]), Data([3])])
            )

            // Then
            #expect(try await service.fetchOrderPhotos("A1") == [Data([2]), Data([3])])
        }
    }

    /// 驗證合併後新增訂單並把來源標記為已合併，刪除後只留下來源
    ///
    /// - Throws: 建立或使用共用資料庫失敗時丟出錯誤
    @Test
    func mergeOrders_合併後刪除_來源維持已合併() async throws {
        try await withService { service in
            // Given
            try await service.saveOrders([
                OrderServiceTestSupport.makeOrder(id: "A1"),
                OrderServiceTestSupport.makeOrder(id: "A2"),
                OrderServiceTestSupport.makeOrder(id: "A3"),
            ])

            // When
            try await service.mergeOrders(
                OrderServiceTestSupport.makeOrder(id: "M1"),
                ["A1", "A2", "不存在"]
            )
            let mergedOrders = try await service.fetchOrders()
            try await service.removeOrder("M1")
            try await service.removeOrder("不存在")
            let remainingOrders = try await service.fetchOrders()

            // Then
            #expect(mergedOrders.map(\.id) == ["A1", "A2", "A3", "M1"])
            #expect(remainingOrders.map(\.id) == ["A1", "A2", "A3"])
            #expect(
                remainingOrders.filter { $0.status == .merged }.map(\.id) == ["A1", "A2"]
            )
        }
    }

    /// 驗證數量超出共用資料庫的範圍時失敗，不夾成另一個數量，整批都不寫入
    ///
    /// - Throws: 建立或使用共用資料庫失敗時丟出錯誤
    @Test
    func saveOrders_數量超出範圍_整批失敗() async throws {
        try await withService { service, stagingDirectory in
            // Given
            let oversizedOrder = LedgerOrder.fixture(
                id: "A2",
                items: [LedgerOrderItem(name: "商品", quantity: 2_147_483_648, unitPrice: 1)],
                photos: [Data([1])]
            )

            // When
            let error = await #expect(throws: PersistenceError.self) {
                try await service.saveOrders([
                    OrderServiceTestSupport.makeOrder(id: "A1"),
                    oversizedOrder,
                ])
            }
            let orders = try await service.fetchOrders()

            // Then
            #expect(error?.resultCode == "unstorableValue")
            #expect(error?.isOutcomeUnknown == false)
            #expect(orders == [])
            #expect(try fileNames(in: stagingDirectory) == [])
        }
    }

    // spectra-scenario: order-photo-attachments / Collection read from the shared database opens no photo file
    /// 驗證兩個照片檔都不見時整批讀取仍然成功，訂單的照片是空的
    ///
    /// - Throws: 建立或使用共用資料庫、或刪除照片檔失敗時丟出錯誤
    @Test
    func fetchOrders_照片檔都不在_讀出沒有照片的訂單() async throws {
        try await withService { service, stagingDirectory in
            // Given
            let photos = [Data([1]), Data([2])]
            try await service.createOrder(
                OrderServiceTestSupport.makeOrder(id: "A1", photos: photos)
            )
            for photo in photos {
                try FileManager.default.removeItem(
                    at: stagingDirectory.deletingLastPathComponent().appending(path: photo.sha256)
                )
            }

            // When
            let orders = try await service.fetchOrders()

            // Then
            #expect(orders == [OrderServiceTestSupport.makeOrder(id: "A1", photos: [])])
        }
    }

    /// 驗證取得照片位置之後檔案剛好被換掉時，重新取得位置並讀出新的照片
    ///
    /// - Throws: 建立或使用共用資料庫失敗時丟出錯誤
    @Test
    func fetchOrderPhotos_讀取途中照片被換掉_讀出新的照片() async throws {
        try await SharedLedgerTestSupport.withLedger { environment in
            // Given
            let readCount = LockIsolated(0)
            var adapter = SharedOrderAdapter(environment: environment, makeUUID: { UUID() })
            adapter.photoReader.readFile = { url in
                let isFirstRead = readCount.withValue { count in
                    count += 1
                    return count == 1
                }
                if isFirstRead {
                    throw CocoaError(.fileReadNoSuchFile)
                }
                return try Data(contentsOf: url)
            }
            let service = adapter.service
            try await service.createOrder(
                OrderServiceTestSupport.makeOrder(id: "A1", photos: [Data([1]), Data([2])])
            )

            // When
            let photos = try await service.fetchOrderPhotos("A1")

            // Then
            #expect(photos == [Data([1]), Data([2])])
            #expect(readCount.value == 3)
        }
    }

    /// 驗證檔案一直讀不出來時只重試一次就回報失敗
    ///
    /// - Throws: 建立或使用共用資料庫失敗時丟出錯誤
    @Test
    func fetchOrderPhotos_檔案一直讀不出來_重試一次後失敗() async throws {
        try await SharedLedgerTestSupport.withLedger { environment in
            // Given
            let readCount = LockIsolated(0)
            var adapter = SharedOrderAdapter(environment: environment, makeUUID: { UUID() })
            adapter.photoReader.readFile = { _ in
                readCount.withValue { $0 += 1 }
                throw CocoaError(.fileReadNoPermission)
            }
            let service = adapter.service
            try await service.createOrder(
                OrderServiceTestSupport.makeOrder(id: "A1", photos: [Data([1])])
            )

            // When
            let error = await #expect(throws: PersistenceError.self) {
                try await service.fetchOrderPhotos("A1")
            }

            // Then
            #expect(error?.resultCode == "photoFileUnreadable")
            #expect(readCount.value == 2)
        }
    }

    // spectra-scenario: primary-store-switch / Opening an order whose photo file is damaged
    /// 驗證照片檔的內容毀損而大小相同時讀取失敗，不把毀損的內容當成照片
    ///
    /// - Throws: 建立或使用共用資料庫失敗時丟出錯誤
    @Test
    func fetchOrderPhotos_檔案內容毀損而大小相同_讀取失敗() async throws {
        try await withService { service, stagingDirectory in
            // Given
            try await service.createOrder(
                OrderServiceTestSupport.makeOrder(id: "A1", photos: [Data([1]), Data([2])])
            )
            let photoURL = stagingDirectory.deletingLastPathComponent()
                .appending(path: Data([2]).sha256)
            try Data([9]).write(to: photoURL)

            // When
            let error = await #expect(throws: PersistenceError.self) {
                try await service.fetchOrderPhotos("A1")
            }

            // Then
            #expect(error?.resultCode == "photoFileUnreadable")
        }
    }

    /// 驗證照片檔不見時讀取照片失敗，不回傳其餘的照片
    ///
    /// - Throws: 建立或使用共用資料庫失敗時丟出錯誤
    @Test
    func fetchOrderPhotos_照片檔不在_讀取失敗() async throws {
        try await withService { service, stagingDirectory in
            // Given
            try await service.createOrder(
                OrderServiceTestSupport.makeOrder(id: "A1", photos: [Data([1]), Data([2])])
            )
            let photoURL = stagingDirectory.deletingLastPathComponent()
                .appending(path: Data([2]).sha256)
            try FileManager.default.removeItem(at: photoURL)

            // When
            let error = await #expect(throws: PersistenceError.self) {
                try await service.fetchOrderPhotos("A1")
            }

            // Then
            #expect(error?.resultCode == "photoFileUnreadable")
        }
    }

    // spectra-scenario: swift-export-interop / A shared operation fails
    /// 驗證資料庫沒有開啟時每個操作都失敗，讀取與寫入的錯誤種類和 SwiftData 相同
    ///
    /// - Throws: 建立或刪除暫存目錄失敗時丟出錯誤
    @Test
    func service_資料庫沒有開啟_回報無法使用() async throws {
        try await SharedLedgerTestSupport.withMirroring { _, environment in
            // Given
            let service = SharedOrderAdapter(environment: environment, makeUUID: { UUID() }).service

            // When
            let readError = await #expect(throws: PersistenceError.self) {
                try await service.fetchOrders()
            }
            let photoError = await #expect(throws: PersistenceError.self) {
                try await service.fetchOrderPhotos("A1")
            }
            let writeError = await #expect(throws: PersistenceError.self) {
                try await service.removeOrder("A1")
            }
            let creationError = await #expect(throws: OrderError.self) {
                try await service.createOrder(OrderServiceTestSupport.makeOrder(id: "A1"))
            }

            // Then
            let unavailable = SharedLedgerError.failed(diagnosticCode: "databaseUnavailable")
            #expect(readError?.fetchFailure == unavailable)
            #expect(photoError?.fetchFailure == unavailable)
            #expect(writeError?.saveFailure == unavailable)
            #expect(creationError?.resultCode == "databaseUnavailable")
        }
    }

    // spectra-scenario: primary-store-switch / The caller is cancelled
    // spectra-scenario: swift-export-interop / A ledger write is cancelled
    /// 驗證等待前一筆寫入時取消呼叫端，仍寫入一次並回報成功，照片暫存檔在返回之後才不見
    ///
    /// - Throws: 建立或使用共用資料庫失敗時丟出錯誤
    @Test(.timeLimit(.minutes(1)))
    func createOrder_等待途中取消呼叫端_仍寫入一次並回報成功() async throws {
        try await SharedLedgerTestSupport.withWriteBackRecorder { environment, recorder in
            // Given
            let writer = KotlinReference(environment.object.ledgerWriter())
            let service = SharedOrderAdapter(environment: environment, makeUUID: { UUID() }).service
            let stagingDirectory = URL(
                filePath: environment.object.orderLedger().photoStagingDirectory
            )
            let hasStarted = Signal()
            let canFinish = Signal()
            let runningWrite = Task {
                await writer.performExclusively {
                    hasStarted.send()
                    await canFinish.wait()
                }
            }
            await hasStarted.wait()
            let creation = Task {
                try await service.createOrder(
                    OrderServiceTestSupport.makeOrder(id: "A1", photos: [Data([1])])
                )
            }
            while try fileNames(in: stagingDirectory).isEmpty {
                try await Task.sleep(for: .milliseconds(1))
            }

            // When
            creation.cancel()
            try await Task.sleep(for: .milliseconds(20))
            let stagedCount = try fileNames(in: stagingDirectory).count
            canFinish.send()
            await runningWrite.value
            try await creation.value

            // Then
            let orders = try await service.fetchOrders()
            #expect(stagedCount == 1)
            #expect(orders.map(\.id) == ["A1"])
            #expect(try await service.fetchOrderPhotos("A1") == [Data([1])])
            #expect(recorder.operations.map(\.object.name) == ["createOrder"])
            #expect(try fileNames(in: stagingDirectory) == [])
        }
    }
}

// MARK: - Nested Types

extension SharedOrderAdapterTests {

    /// 新增訂單的操作
    enum Insertion: CaseIterable, Sendable {

        /// 新增一筆訂單
        case createOrder

        /// 合併訂單
        case mergeOrders
    }
}

private extension SharedOrderAdapterTests.Insertion {

    /// 執行這個操作
    ///
    /// - Parameters:
    ///   - order: 要新增的訂單
    ///   - service: 要呼叫的訂單 Service
    /// - Throws: Service 丟出的錯誤
    func perform(_ order: LedgerOrder, with service: OrderService) async throws(OrderError) {
        switch self {
        case .createOrder:
            try await service.createOrder(order)

        case .mergeOrders:
            try await service.mergeOrders(order, [])
        }
    }
}

// MARK: - Private Method

private extension SharedOrderAdapterTests {

    /// 以空的共用資料庫執行測試
    ///
    /// - Parameter body: 使用訂單 Service 的測試，另外收到照片的暫存目錄
    /// - Throws: 建立或刪除共用資料庫、或 `body` 失敗時丟出錯誤
    func withService(_ body: (OrderService, URL) async throws -> Void) async throws {
        try await SharedLedgerTestSupport.withLedger { environment in
            let adapter = SharedOrderAdapter(environment: environment, makeUUID: { UUID() })
            let stagingPath = environment.object.orderLedger().photoStagingDirectory
            try await body(adapter.service, URL(filePath: stagingPath))
        }
    }

    /// 以空的共用資料庫執行測試
    ///
    /// - Parameter body: 使用訂單 Service 的測試
    /// - Throws: 建立或刪除共用資料庫、或 `body` 失敗時丟出錯誤
    func withService(_ body: (OrderService) async throws -> Void) async throws {
        try await withService { service, _ in try await body(service) }
    }

    /// 列出目錄內的檔案
    ///
    /// - Parameter directory: 目錄
    /// - Returns: 檔名
    /// - Throws: 讀不到目錄時丟出錯誤
    func fileNames(in directory: URL) throws -> [String] {
        try FileManager.default.contentsOfDirectory(atPath: directory.path)
    }
}

private extension PersistenceError {

    /// 讀取失敗時，共用資料庫回報的原因
    var fetchFailure: SharedLedgerError? {
        guard case .fetchFailed(let underlying) = self else {
            return nil
        }
        return underlying as? SharedLedgerError
    }

    /// 寫入失敗時，共用資料庫回報的原因
    var saveFailure: SharedLedgerError? {
        guard case .saveFailed(let underlying) = self else {
            return nil
        }
        return underlying as? SharedLedgerError
    }
}
