//
//  OrderMirrorTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/24.
//

import Foundation
import Testing

@testable import BuyLedger

/// `OrderMirror` 的單元測試
struct OrderMirrorTests {

    // spectra-scenario: shadow-dual-write / Saving an order during the shadow period
    /// 驗證每一個寫入都以相同的參數先後在兩邊各執行一次，結果相同時照樣記錄
    ///
    /// - Parameters:
    ///   - operation: 要執行的寫入
    ///   - direction: 雙寫的方向
    /// - Throws: 建立或刪除暫存目錄失敗、或寫入失敗時丟出錯誤
    @Test(arguments: WriteOperation.allCases, MirrorDirection.allCases)
    func service_每一個寫入_兩邊以相同的參數各執行一次(
        operation: WriteOperation,
        direction: MirrorDirection
    ) async throws {
        try await SharedLedgerTestSupport.withMirroring(direction: direction) { mirroring, writes in
            // Given
            let log = EventLog()
            let mirror = OrderMirror(
                pair: MirroredPair(
                    legacy: makeService("SwiftData", log: log),
                    shared: makeService("共用", log: log),
                    mirroring: mirroring
                )
            )

            // When
            try await operation.perform(with: mirror.service)
            await mirroring.coordinator.waitUntilIdle()

            // Then
            #expect(log.events == direction.storeNames.map { "\($0) \(operation.event)" })
            #expect(
                writes.entries
                    == [MirroredWriteLog.Entry(operationName: operation.rawValue, outcome: .same)]
            )
        }
    }

    // spectra-scenario: shadow-dual-write / The shared repository fails
    /// 驗證共用資料庫每次都失敗時，呼叫端照樣成功，並記下失敗的代碼
    ///
    /// - Parameter operation: 要執行的寫入
    /// - Throws: 建立或刪除暫存目錄失敗、或寫入失敗時丟出錯誤
    @Test(arguments: WriteOperation.allCases)
    func service_共用資料庫失敗_呼叫端不受影響(operation: WriteOperation) async throws {
        try await SharedLedgerTestSupport.withMirroring { mirroring, writes in
            // Given
            let log = EventLog()
            let failure = SharedLedgerError.failed(diagnosticCode: "SQLITE_FULL")
            let mirror = OrderMirror(
                pair: MirroredPair(
                    legacy: makeService("SwiftData", log: log),
                    shared: makeService("共用", log: log, failure: failure),
                    mirroring: mirroring
                )
            )

            // When
            try await operation.perform(with: mirror.service)
            await mirroring.coordinator.waitUntilIdle()

            // Then
            let difference = ReturnedContentDifference(
                legacyCode: "succeeded",
                sharedCode: "SQLITE_FULL",
                fieldNames: []
            )
            #expect(
                writes.entries == [
                    MirroredWriteLog.Entry(
                        operationName: operation.rawValue,
                        outcome: .different(difference)
                    ),
                ]
            )
        }
    }

    // spectra-scenario: shadow-dual-write / The SwiftData write fails
    /// 驗證 SwiftData 寫入失敗時不在共用資料庫執行，呼叫端收到原本的錯誤
    ///
    /// - Parameter operation: 要執行的寫入
    /// - Throws: 建立或刪除暫存目錄失敗時丟出錯誤
    @Test(arguments: WriteOperation.allCases)
    func service_SwiftData失敗_不在共用資料庫執行(operation: WriteOperation) async throws {
        try await SharedLedgerTestSupport.withMirroring { mirroring, writes in
            // Given
            let log = EventLog()
            let failure = SharedLedgerError.failed(diagnosticCode: "primaryFailed")
            let mirror = OrderMirror(
                pair: MirroredPair(
                    legacy: makeService("SwiftData", log: log, failure: failure),
                    shared: makeService("共用", log: log),
                    mirroring: mirroring
                )
            )

            // When
            let error = await #expect(throws: (any Error).self) {
                try await operation.perform(with: mirror.service)
            }
            await mirroring.coordinator.waitUntilIdle()

            // Then
            #expect((error as? any MirroredOperationError)?.resultCode == "primaryFailed")
            #expect(log.events == ["SwiftData \(operation.event)"])
            #expect(writes.entries == [])
        }
    }

    // spectra-scenario: shadow-dual-write / Reading after the switch
    /// 驗證讀取訂單與照片都只使用主要來源
    ///
    /// - Parameter direction: 雙寫的方向
    /// - Throws: 建立或刪除暫存目錄失敗、或讀取失敗時丟出錯誤
    @Test(arguments: MirrorDirection.allCases)
    func service_讀取_只使用主要來源(direction: MirrorDirection) async throws {
        try await SharedLedgerTestSupport.withMirroring(direction: direction) { mirroring, writes in
            // Given
            let log = EventLog()
            let mirror = OrderMirror(
                pair: MirroredPair(
                    legacy: makeService("SwiftData", log: log),
                    shared: makeService("共用", log: log),
                    mirroring: mirroring
                )
            )

            // When
            _ = try await mirror.service.fetchOrders()
            _ = try await mirror.service.fetchOrderPhotos("A1")
            await mirroring.coordinator.waitUntilIdle()

            // Then
            let primaryName = direction.storeNames[0]
            #expect(
                log.events == ["\(primaryName) fetchOrders", "\(primaryName) fetchOrderPhotos(A1)"]
            )
            #expect(writes.entries == [])
        }
    }

    // spectra-scenario: primary-store-switch / Opening an order whose photo file is damaged
    /// 驗證只有照片檔讀不出來時才要求補回，讀取被取消或資料庫失敗時不要求
    ///
    /// - Parameters:
    ///   - failure: 讀取照片的錯誤
    ///   - events: 預期的事件
    /// - Throws: 建立或刪除暫存目錄失敗時丟出錯誤
    @Test(arguments: [
        (SharedLedgerError.photoFileUnreadable, ["共用 fetchOrderPhotos(A1)", "補回 A1"]),
        (.interrupted, ["共用 fetchOrderPhotos(A1)"]),
        (.failed(diagnosticCode: "SQLITE_IOERR"), ["共用 fetchOrderPhotos(A1)"]),
    ])
    func fetchOrderPhotos_讀取失敗_只有照片檔讀不出來才要求補回(
        failure: SharedLedgerError,
        events: [String]
    ) async throws {
        // Given
        let log = EventLog()
        try await SharedLedgerTestSupport.withMirroring(
            direction: .afterSwitch,
            requestPhotoRepair: { log.append("補回 \($0)") }
        ) { mirroring, _ in
            let mirror = OrderMirror(
                pair: MirroredPair(
                    legacy: makeService("SwiftData", log: log),
                    shared: makeService("共用", log: log, photoFailure: failure),
                    mirroring: mirroring
                )
            )

            // When
            let error = await #expect(throws: PersistenceError.self) {
                try await mirror.service.fetchOrderPhotos("A1")
            }

            // Then
            #expect(error?.resultCode == failure.resultCode)
            #expect(log.events == events)
        }
    }

    /// 驗證讀取探針比較兩邊讀出的訂單與順序
    ///
    /// - Parameter comparison: 兩邊讀出的內容與預期的結果
    /// - Throws: 建立或刪除暫存目錄失敗、或讀取失敗時丟出錯誤
    @Test(arguments: [
        ReadComparison(
            testDescription: "內容與順序都相同",
            secondaryOrders: .success(["A2", "A1"]),
            expected: .same
        ),
        ReadComparison(
            testDescription: "順序不同",
            secondaryOrders: .success(["A1", "A2"]),
            expected: .different(
                ReturnedContentDifference(
                    legacyCode: "succeeded",
                    sharedCode: "succeeded",
                    fieldNames: ["id"]
                )
            )
        ),
        ReadComparison(
            testDescription: "共用資料庫讀不出來",
            secondaryOrders: .failure(.failed(diagnosticCode: "SQLITE_CORRUPT")),
            expected: .different(
                ReturnedContentDifference(
                    legacyCode: "succeeded",
                    sharedCode: "SQLITE_CORRUPT",
                    fieldNames: []
                )
            )
        ),
        ReadComparison(
            testDescription: "讀取途中被取消",
            secondaryOrders: .failure(.interrupted),
            expected: .unknown
        ),
    ])
    func readProbes_兩邊讀出的訂單_回報是否相同(comparison: ReadComparison) async throws {
        try await SharedLedgerTestSupport.withMirroring { mirroring, _ in
            // Given
            var primary = makeService("SwiftData", log: EventLog())
            primary.fetchOrders = { Self.makeOrders(["A2", "A1"]) }
            var secondary = makeService("共用", log: EventLog())
            secondary.fetchOrders = { () throws(PersistenceError) in
                do throws(SharedLedgerError) {
                    return Self.makeOrders(try comparison.secondaryOrders.get())
                } catch {
                    throw .fetchFailed(underlying: error)
                }
            }
            let mirror = OrderMirror(
                pair: MirroredPair(legacy: primary, shared: secondary, mirroring: mirroring)
            )
            let probe = try #require(mirror.readProbes.first)

            // When
            let compareSecondary = try await probe.readPrimary()
            let outcome = await compareSecondary()

            // Then
            #expect(mirror.readProbes.map(\.operationName) == ["fetchOrders"])
            #expect(outcome == comparison.expected)
        }
    }
}

// MARK: - Nested Types

extension OrderMirrorTests {

    /// `OrderService` 的寫入，原始值是寫進問題紀錄的操作名稱
    enum WriteOperation: String, CaseIterable, Sendable {

        /// 新增一筆訂單
        case createOrder

        /// 新增或更新一筆訂單
        case saveOrder

        /// 新增或更新多筆訂單
        case saveOrders

        /// 新增或更新一筆訂單與照片
        case saveOrderPersistingPhotos

        /// 刪除一筆訂單
        case removeOrder

        /// 合併訂單
        case mergeOrders
    }

    /// 一組兩邊讀出的內容
    struct ReadComparison: CustomTestStringConvertible, Sendable {

        /// 顯示在測試結果的說明
        let testDescription: String

        /// 共用資料庫讀出的訂單編號；SwiftData 固定讀出 `A2`、`A1`
        let secondaryOrders: Result<[String], SharedLedgerError>

        /// 預期的比較結果
        let expected: MirroredWriteOutcome
    }
}

private extension OrderMirrorTests.WriteOperation {

    /// 執行後預期記下的事件
    var event: String {
        switch self {
        case .createOrder, .saveOrder, .removeOrder:
            return "\(rawValue)(A1)"

        case .saveOrders:
            return "saveOrders(A1,A2)"

        case .saveOrderPersistingPhotos:
            return "saveOrderPersistingPhotos(A1,照片 1 張)"

        case .mergeOrders:
            return "mergeOrders(M1,A1,A2)"
        }
    }

    /// 執行這個寫入
    ///
    /// - Parameter service: 要呼叫的訂單 Service
    /// - Throws: Service 丟出的錯誤
    func perform(with service: OrderService) async throws {
        switch self {
        case .createOrder:
            try await service.createOrder(OrderServiceTestSupport.makeOrder(id: "A1"))

        case .saveOrder:
            try await service.saveOrder(OrderServiceTestSupport.makeOrder(id: "A1"))

        case .saveOrders:
            try await service.saveOrders([
                OrderServiceTestSupport.makeOrder(id: "A1"),
                OrderServiceTestSupport.makeOrder(id: "A2"),
            ])

        case .saveOrderPersistingPhotos:
            try await service.saveOrderPersistingPhotos(
                OrderServiceTestSupport.makeOrder(id: "A1", photos: [Data([1])])
            )

        case .removeOrder:
            try await service.removeOrder("A1")

        case .mergeOrders:
            try await service.mergeOrders(
                OrderServiceTestSupport.makeOrder(id: "M1"),
                ["A1", "A2"]
            )
        }
    }
}

// MARK: - Private Method

private extension OrderMirrorTests {

    /// 建立只記下呼叫內容的訂單 Service
    ///
    /// - Parameters:
    ///   - name: 記在每個事件前面的名稱
    ///   - log: 記下呼叫的地方
    ///   - failure: 每次寫入都丟出的錯誤，`nil` 時成功
    ///   - photoFailure: 每次讀取照片都丟出的錯誤，`nil` 時成功
    /// - Returns: 訂單 Service
    func makeService(
        _ name: String,
        log: EventLog,
        failure: SharedLedgerError? = nil,
        photoFailure: SharedLedgerError? = nil
    ) -> OrderService {
        let write: @Sendable (String) throws(PersistenceError) -> Void = { event in
            log.append("\(name) \(event)")
            if let failure {
                throw .saveFailed(underlying: failure)
            }
        }
        let insert: @Sendable (String) throws(OrderError) -> Void = { event in
            do throws(PersistenceError) {
                try write(event)
            } catch {
                throw .storage(error)
            }
        }
        return OrderService(
            fetchOrders: {
                log.append("\(name) fetchOrders")
                return []
            },
            createOrder: { order throws(OrderError) in
                try insert("createOrder(\(order.id))")
            },
            saveOrder: { order throws(PersistenceError) in
                try write("saveOrder(\(order.id))")
            },
            saveOrders: { orders throws(PersistenceError) in
                try write("saveOrders(\(orders.map(\.id).joined(separator: ",")))")
            },
            fetchOrderPhotos: { id throws(PersistenceError) in
                log.append("\(name) fetchOrderPhotos(\(id))")
                if let photoFailure {
                    throw .fetchFailed(underlying: photoFailure)
                }
                return []
            },
            saveOrderPersistingPhotos: { order throws(PersistenceError) in
                try write("saveOrderPersistingPhotos(\(order.id),照片 \(order.photos.count) 張)")
            },
            removeOrder: { id throws(PersistenceError) in
                try write("removeOrder(\(id))")
            },
            mergeOrders: { order, consumedIDs throws(OrderError) in
                try insert("mergeOrders(\(([order.id] + consumedIDs).joined(separator: ",")))")
            }
        )
    }

    /// 建立只有編號不同的訂單
    ///
    /// - Parameter ids: 訂單編號
    /// - Returns: 依傳入順序排列的訂單
    static func makeOrders(_ ids: [String]) -> [LedgerOrder] {
        ids.map { OrderServiceTestSupport.makeOrder(id: $0) }
    }
}
