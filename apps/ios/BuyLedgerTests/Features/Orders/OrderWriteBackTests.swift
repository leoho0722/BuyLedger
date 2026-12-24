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
            let shared = SharedOrderAdapter(environment: environment, makeUUID: { UUID() }).service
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

    /// 驗證存檔時既有的訂單在兩邊都保留原本的照片，只有新增的訂單寫入照片
    ///
    /// - Throws: 建立或使用資料庫失敗時丟出錯誤
    @Test
    func replay_存檔包含新訂單_只有新訂單寫入照片() async throws {
        try await SharedLedgerTestSupport.withWriteBackRecorder { environment, recorder in
            // Given
            let database = BuyLedgerDatabaseTestSupport.makeInMemoryDatabase()
            let shared = SharedOrderAdapter(environment: environment, makeUUID: { UUID() }).service
            let legacy = OrderService.swiftData(database: database)
            try await shared.createOrder(makeOrder("A1", photos: [Data([1])]))

            // When
            try await shared.saveOrders([
                makeOrder("A1", photos: [Data([9])]),
                makeOrder("A2", photos: [Data([2]), Data([1])]),
            ])
            let outcomes = await replayAll(recorder, in: database)

            // Then
            #expect(outcomes == [.same, .same])
            #expect(try await legacy.fetchOrderPhotos("A1") == [Data([1])])
            #expect(try await legacy.fetchOrderPhotos("A2") == [Data([2]), Data([1])])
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
            let shared = SharedOrderAdapter(environment: environment, makeUUID: { UUID() }).service
            let legacy = OrderService.swiftData(database: database)
            try await shared.createOrder(makeOrder("A1", photos: [Data([1])]))
            #expect(await replayAll(recorder, in: database) == [.same])
            let edited = makeOrder("A1", notes: "改過的備註", photos: [Data([2])])
            try await shared.saveOrderPersistingPhotos(edited)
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
            name: "saveOrders",
            orders: [.fixture(id: "A1"), .fixture(id: "A2", chargedAmount: "abc")],
            newPhotos: []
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
            try await service.saveOrders(
                ["A1", "A2"].map {
                    OrderServiceTestSupport.makeFullFieldOrder(
                        id: $0,
                        variant: .updated,
                        photos: photos
                    )
                }
            )

        case .savePersistingPhotos:
            try await service.saveOrderPersistingPhotos(
                OrderServiceTestSupport.makeFullFieldOrder(
                    id: "A1",
                    variant: .updated,
                    photos: photos
                )
            )

        case .remove:
            try await service.removeOrder("A1")

        case .merge:
            try await service.mergeOrders(
                OrderServiceTestSupport.makeFullFieldOrder(
                    id: "M1",
                    variant: .updated,
                    photos: photos
                ),
                ["A1", "A2"]
            )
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
