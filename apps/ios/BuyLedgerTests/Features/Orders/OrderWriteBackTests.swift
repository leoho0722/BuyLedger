//
//  OrderWriteBackTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerShared
import BuyLedgerSharedData
import Foundation
import Testing

@testable import BuyLedger

/// `OrderWriteBack` 的單元測試，操作由真的共用資料庫交出
struct OrderWriteBackTests {

    /// 驗證每一種寫入在 SwiftData 重做之後，訂單與照片都和共用資料庫相同
    ///
    /// - Parameter write: 要執行的寫入
    /// - Throws: 建立或使用資料庫失敗時丟出錯誤
    @Test(arguments: Write.allCases)
    func replay_每一種寫入_SwiftData和共用資料庫相同(write: Write) async throws {
        try await SharedLedgerTestSupport.withWriteBackRecorder { environment, recorder in
            // Given
            let database = BuyLedgerDatabaseTestSupport.makeInMemoryDatabase()
            let shared = SharedOrderTestAccess(
                environment: environment,
                makeUUID: { UUID() }
            ).service
            let legacy = OrderService.swiftData(database: database)
            try await shared.createOrder(makeOrder("A1", photos: [Data([1]), Data([2, 3])]))
            try await shared.createOrder(makeOrder("A2", photos: []))
            // 要在下一筆寫入之前重做，它可能會刪除這些照片檔
            #expect(await replayAll(recorder, in: database) == [.same, .same])

            // When
            try await write.perform(with: shared)
            let outcome = await LedgerWriteBack(database: database)
                .replay(try #require(recorder.operations.last).object)

            // Then
            #expect(recorder.operations.count == 3)
            #expect(try lastWrite(of: recorder) == write)
            #expect(outcome == .same)
            let orders = try await shared.fetchOrders()
            let difference = makeContent(of: try await legacy.fetchOrders())
                .difference(from: makeContent(of: orders))
            #expect(difference == nil)
            for order in orders {
                let photos = try await shared.fetchOrderPhotos(order.id)
                #expect(try await legacy.fetchOrderPhotos(order.id) == photos)
            }
        }
    }

    // spectra-scenario: primary-store-switch / Changing the status of an order with photos
    /// 驗證只改狀態或收款狀態的寫回，SwiftData 的整筆內容和共用資料庫相同，照片不變
    ///
    /// - Parameter update: 只改一個欄位的寫入
    /// - Throws: 建立或使用資料庫失敗時丟出錯誤
    @Test(arguments: FieldUpdate.allCases)
    func replay_只改一個欄位_整筆相同而且照片不變(update: FieldUpdate) async throws {
        try await SharedLedgerTestSupport.withWriteBackRecorder { environment, recorder in
            // Given
            let database = BuyLedgerDatabaseTestSupport.makeInMemoryDatabase()
            let shared = SharedOrderTestAccess(
                environment: environment,
                makeUUID: { UUID() }
            ).service
            let legacy = OrderService.swiftData(database: database)
            let photos = [Data([1]), Data([2, 3])]
            try await shared.createOrder(makeOrder("A1", photos: photos))
            #expect(await replayAll(recorder, in: database) == [.same])
            let stored = try #require(try await shared.fetchOrders().first)

            // When
            try await update.perform(on: SeenOrder(stored), with: shared)
            let operation = try #require(recorder.operations.last)
            let outcome = await LedgerWriteBack(database: database).replay(operation.object)

            // Then
            #expect(recorder.operations.count == 2)
            #expect(try lastWrite(of: recorder) == .saveOrders)
            #expect(outcome == .same)
            let orders = try await shared.fetchOrders()
            #expect(orders.map(\.status) == [update.expectedStatus])
            #expect(orders.map(\.paymentReceiptStatus) == [update.expectedReceiptStatus])
            let difference = makeContent(of: try await legacy.fetchOrders())
                .difference(from: makeContent(of: orders))
            #expect(difference == nil)
            #expect(try await legacy.fetchOrderPhotos("A1") == photos)
            #expect(try await shared.fetchOrderPhotos("A1") == photos)
        }
    }

    /// 驗證一次更新兩筆訂單的狀態時，寫回包含兩筆，SwiftData 的內容和共用資料庫相同，照片不變
    ///
    /// - Throws: 建立或使用資料庫失敗時丟出錯誤
    @Test
    func replay_批次更新兩筆狀態_全部套用而且照片不變() async throws {
        try await SharedLedgerTestSupport.withWriteBackRecorder { environment, recorder in
            // Given
            let database = BuyLedgerDatabaseTestSupport.makeInMemoryDatabase()
            let shared = SharedOrderTestAccess(
                environment: environment,
                makeUUID: { UUID() }
            ).service
            let legacy = OrderService.swiftData(database: database)
            let photos = ["A1": [Data([1])], "A2": [Data([2, 3]), Data([4])]]
            for id in photos.keys.sorted() {
                try await shared.createOrder(makeOrder(id, photos: photos[id] ?? []))
            }
            #expect(await replayAll(recorder, in: database) == [.same, .same])
            let seen = try await shared.fetchOrders().map { SeenOrder($0) }

            // When
            _ = try await shared.updateStatus(seen, .purchased)
            let operation = try #require(recorder.operations.last)
            let outcome = await LedgerWriteBack(database: database).replay(operation.object)

            // Then
            #expect(recorder.operations.count == 3)
            #expect(try lastWrite(of: recorder) == .saveOrders)
            #expect(outcome == .same)
            let orders = try await shared.fetchOrders()
            #expect(orders.map(\.status) == [.purchased, .purchased])
            let difference = makeContent(of: try await legacy.fetchOrders())
                .difference(from: makeContent(of: orders))
            #expect(difference == nil)
            for (id, expected) in photos {
                #expect(try await legacy.fetchOrderPhotos(id) == expected)
            }
        }
    }

    /// 驗證照片檔不在或內容和紀錄不同時整筆不重做，SwiftData 原本的訂單與照片不變
    ///
    /// - Parameter damage: 照片檔的狀況
    /// - Throws: 建立或使用資料庫、或改變照片檔失敗時丟出錯誤
    @Test(arguments: PhotoDamage.allCases)
    func replay_照片檔讀不出來_結果不明而且SwiftData不變(damage: PhotoDamage) async throws {
        try await SharedLedgerTestSupport.withWriteBackRecorder { environment, recorder in
            // Given
            let database = BuyLedgerDatabaseTestSupport.makeInMemoryDatabase()
            let shared = SharedOrderTestAccess(
                environment: environment,
                makeUUID: { UUID() }
            ).service
            let legacy = OrderService.swiftData(database: database)
            try await shared.createOrder(makeOrder("A1", photos: [Data([1])]))
            #expect(await replayAll(recorder, in: database) == [.same])
            let edited = makeOrder("A1", notes: "改過的備註", photos: [Data([2])])
            let base = try #require(try await shared.fetchOrders().first)
            try await shared.saveOrderPersistingPhotos(edited, base)
            let ledger = KotlinReference(environment.object.orderLedger())
            guard case .loaded(let photos) = try await ledger.object
                .fetchOrderPhotos(orderId: "A1").sealedType() else {
                Issue.record("讀不到照片檔的位置")
                return
            }
            let photo = try #require(photos.value.photos.first)
            try damage.apply(to: URL(filePath: photo.path))

            // When
            let operation = try #require(recorder.operations.last)
            let outcome = await LedgerWriteBack(database: database).replay(operation.object)

            // Then
            #expect(outcome == .unknown)
            #expect(try await legacy.fetchOrders().map(\.notes) == [""])
            #expect(try await legacy.fetchOrderPhotos("A1") == [Data([1])])
        }
    }

    /// 驗證 SwiftData 已經有相同編號的訂單時記為不同，原本的訂單不變
    ///
    /// - Throws: 建立或使用資料庫失敗時丟出錯誤
    @Test
    func replay_編號已存在_記為不同() async throws {
        // Given
        let database = BuyLedgerDatabaseTestSupport.makeInMemoryDatabase()
        let legacy = OrderService.swiftData(database: database)
        try await legacy.createOrder(makeOrder("A1", photos: [Data([1])]))
        let operation = SharedData.OrderWriteBackOperation.Create(
            order: .fixture(id: "A1"),
            photos: []
        )

        // When
        let outcome = await OrderWriteBack(database: database).replay(operation)

        // Then
        let difference = ReturnedContentDifference(
            legacyCode: "identifierCollision",
            sharedCode: "succeeded",
            fieldNames: []
        )
        #expect(outcome == .different(difference))
        #expect(try await legacy.fetchOrderPhotos("A1") == [Data([1])])
    }

    /// 驗證有讀不懂的值時不重做，也不寫入同一批的其他訂單
    ///
    /// - Throws: 使用資料庫失敗時丟出錯誤
    @Test
    func replay_金額讀不懂_結果不明而且整批不寫入() async throws {
        // Given
        let database = BuyLedgerDatabaseTestSupport.makeInMemoryDatabase()
        let operation = SharedData.OrderWriteBackOperation.SaveOrders(
            name: "updateStatus",
            orders: [.fixture(id: "A1"), .fixture(id: "A2", chargedAmount: "abc")]
        )

        // When
        let outcome = await OrderWriteBack(database: database).replay(operation)

        // Then
        #expect(outcome == .unknown)
        #expect(try await OrderService.swiftData(database: database).fetchOrders() == [])
    }
}

// MARK: - Nested Types

extension OrderWriteBackTests {

    /// 每一種寫回操作各一個
    enum Write: CaseIterable, Sendable {

        /// 新增訂單
        case create

        /// 存檔，保留原本的照片
        case saveOrders

        /// 存檔並取代照片
        case savePersistingPhotos

        /// 刪除訂單
        case remove

        /// 合併訂單
        case merge
    }

    /// 只改一個欄位的寫入
    enum FieldUpdate: CaseIterable, Sendable {

        /// 改訂單狀態
        case status

        /// 改收款狀態
        case receiptStatus
    }

    /// 照片檔讀不出來的狀況
    enum PhotoDamage: CaseIterable, Sendable {

        /// 檔案不在
        case missing

        /// 大小相同，內容不同
        case altered
    }
}

private extension OrderWriteBackTests.Write {

    /// 對應的寫回操作；新增操作時編譯會失敗，要同時加上測試
    ///
    /// - Parameter operation: 共用資料庫交出的操作
    init(_ operation: SharedData.OrderWriteBackOperation_SealedType) {
        switch operation {
        case .create:
            self = .create

        case .saveOrders:
            self = .saveOrders

        case .savePersistingPhotos:
            self = .savePersistingPhotos

        case .remove:
            self = .remove

        case .merge:
            self = .merge
        }
    }

    /// 執行這個寫入；資料庫裡已經有 `A1` 與 `A2`
    ///
    /// - Parameter service: 要呼叫的訂單 Service
    /// - Throws: Service 丟出的錯誤
    func perform(with service: OrderService) async throws {
        let photos = [Data([2, 3]), Data([4])]
        switch self {
        case .create:
            try await service.createOrder(
                OrderServiceTestSupport.makeFullFieldOrder(
                    id: "A3",
                    variant: .updated,
                    photos: photos
                )
            )

        case .saveOrders:
            let base = try #require(try await service.fetchOrders().first { $0.id == "A1" })
            try await service.saveOrder(
                OrderServiceTestSupport.makeFullFieldOrder(
                    id: "A1",
                    variant: .updated,
                    photos: photos
                ),
                base
            )

        case .savePersistingPhotos:
            let base = try #require(try await service.fetchOrders().first { $0.id == "A1" })
            try await service.saveOrderPersistingPhotos(
                OrderServiceTestSupport.makeFullFieldOrder(
                    id: "A1",
                    variant: .updated,
                    photos: photos
                ),
                base
            )

        case .remove:
            try await service.removeOrder("A1")

        case .merge:
            let sources = try await service.fetchOrders()
            try await service.mergeOrders(
                OrderServiceTestSupport.makeFullFieldOrder(
                    id: "M1",
                    variant: .updated,
                    photos: photos
                ),
                sources
            )
        }
    }
}

private extension OrderWriteBackTests.FieldUpdate {

    /// 寫入後的訂單狀態；原本是報價中
    var expectedStatus: OrderStatus {
        switch self {
        case .status:
            return .purchased

        case .receiptStatus:
            return .quoting
        }
    }

    /// 寫入後的收款狀態；原本是已收款
    var expectedReceiptStatus: PaymentReceiptStatus {
        switch self {
        case .status:
            return .received

        case .receiptStatus:
            return .pending
        }
    }

    /// 只改這個欄位
    ///
    /// - Parameters:
    ///   - order: 要改的訂單與目前看到的狀態
    ///   - service: 要呼叫的訂單 Service
    /// - Throws: Service 丟出的錯誤
    func perform(on order: SeenOrder, with service: OrderService) async throws {
        switch self {
        case .status:
            _ = try await service.updateStatus([order], .purchased)

        case .receiptStatus:
            _ = try await service.updateReceiptStatus(order, .pending)
        }
    }
}

private extension OrderWriteBackTests.PhotoDamage {

    /// 讓照片檔變成這個狀況
    ///
    /// - Parameter photo: 照片檔的位置
    /// - Throws: 改變檔案失敗時丟出錯誤
    func apply(to photo: URL) throws {
        try FileManager.default.removeItem(at: photo)
        if self == .altered {
            try Data([7]).write(to: photo)
        }
    }
}

// MARK: - Private Method

private extension OrderWriteBackTests {

    /// 建立每個欄位都有內容的訂單，備註預設是空的
    ///
    /// - Parameters:
    ///   - id: 訂單編號
    ///   - notes: 訂單的備註
    ///   - photos: 訂單的照片
    /// - Returns: 訂單
    func makeOrder(_ id: String, notes: String = "", photos: [Data]) -> LedgerOrder {
        OrderServiceTestSupport.makeFullFieldOrder(id: id, variant: .original, photos: photos)
            .rebuilt(notes: notes)
    }

    /// 整理成可以比較的內容；SwiftData 沒有固定日期相同的訂單的順序，所以依編號排列
    ///
    /// - Parameter orders: 讀出的訂單
    /// - Returns: 不含照片與每次讀出都不同的識別碼的內容
    func makeContent(of orders: [LedgerOrder]) -> ReturnedContent {
        ReturnedContent(orders: orders.sorted { $0.id < $1.id })
    }

    /// 依序重做目前為止的每一筆寫入
    ///
    /// - Parameters:
    ///   - recorder: 記下寫入的掛勾
    ///   - database: 要重做的 SwiftData 資料庫
    /// - Returns: 每一筆的結果
    func replayAll(
        _ recorder: WriteBackRecorder,
        in database: BuyLedgerDatabase
    ) async -> [MirroredWriteOutcome] {
        let writeBack = LedgerWriteBack(database: database)
        var outcomes: [MirroredWriteOutcome] = []
        for operation in recorder.operations {
            outcomes.append(await writeBack.replay(operation.object))
        }
        return outcomes
    }

    /// 最後一筆寫入的種類
    ///
    /// - Parameter recorder: 記下寫入的掛勾
    /// - Returns: 寫入的種類，不是訂單的寫入時為 `nil`
    /// - Throws: 還沒有寫入時丟出錯誤
    func lastWrite(of recorder: WriteBackRecorder) throws -> Write? {
        let operation = try #require(recorder.operations.last)
        guard case .orderWriteBackOperation(let orderOperation) =
            operation.object.sealedType() else {
            return nil
        }
        return Write(orderOperation)
    }
}
