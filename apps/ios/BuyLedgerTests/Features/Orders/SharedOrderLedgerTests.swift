//
//  SharedOrderLedgerTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/24.
//

import BuyLedgerShared
import BuyLedgerSharedData
import Foundation
import Testing

@testable import BuyLedger

/// 共用模組訂單讀寫入口的測試，使用真的共用資料庫
struct SharedOrderLedgerTests {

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

    /// 驗證以讀到的內容為基底更新既有訂單時保留原本的照片，不寫暫存檔
    ///
    /// - Throws: 建立或使用共用資料庫失敗時丟出錯誤
    @Test
    func saveOrder_更新既有訂單_保留原本的照片() async throws {
        try await withService { service, stagingDirectory in
            // Given
            try await service.createOrder(
                OrderServiceTestSupport.makeOrder(id: "A1", photos: [Data([1])])
            )
            let base = try #require(try await service.fetchOrders().first)

            // When
            try await service.saveOrder(
                base.rebuilt(paymentMethod: "轉帳", photos: [Data([9])]),
                base
            )

            // Then
            let orders = try await service.fetchOrders()
            #expect(orders.map(\.id) == ["A1"])
            #expect(orders.map(\.paymentMethod) == ["轉帳"])
            #expect(try await service.fetchOrderPhotos("A1") == [Data([1])])
            #expect(try fileNames(in: stagingDirectory) == [])
        }
    }

    // spectra-scenario: order-write-integrity / Update intent still replaces
    /// 驗證取代照片時整份換成傳入的照片，其他欄位也一併更新
    ///
    /// - Throws: 建立或使用共用資料庫失敗時丟出錯誤
    @Test
    func saveOrderPersistingPhotos_已有照片_換成傳入的照片() async throws {
        try await withService { service in
            // Given
            try await service.createOrder(
                OrderServiceTestSupport.makeOrder(id: "A1", photos: [Data([1]), Data([2])])
            )
            let base = try #require(try await service.fetchOrders().first)

            // When
            try await service.saveOrderPersistingPhotos(
                base.rebuilt(notes: "換照片", photos: [Data([2]), Data([3])]),
                base
            )

            // Then
            #expect(try await service.fetchOrders().map(\.notes) == ["換照片"])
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
            for id in ["A1", "A2", "A3"] {
                try await service.createOrder(OrderServiceTestSupport.makeOrder(id: id))
            }
            let sources = try await service.fetchOrders().filter { ["A1", "A2"].contains($0.id) }

            // When
            try await service.mergeOrders(OrderServiceTestSupport.makeOrder(id: "M1"), sources)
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

    /// 驗證數量超出共用資料庫的範圍時失敗，不夾成另一個數量，新訂單與來源的狀態都不寫入
    ///
    /// - Throws: 建立或使用共用資料庫失敗時丟出錯誤
    @Test
    func mergeOrders_數量超出範圍_整批失敗() async throws {
        try await withService { service, stagingDirectory in
            // Given
            try await service.createOrder(OrderServiceTestSupport.makeOrder(id: "A1"))
            let sources = try await service.fetchOrders()
            let oversizedOrder = LedgerOrder.fixture(
                id: "M1",
                items: [
                    LedgerOrderItem(id: UUID(1), name: "商品", quantity: 2_147_483_648, unitPrice: 1),
                ],
                photos: [Data([1])]
            )

            // When
            let error = await #expect(throws: OrderError.self) {
                try await service.mergeOrders(oversizedOrder, sources)
            }
            let orders = try await service.fetchOrders()

            // Then
            #expect(error?.resultCode == "unstorableValue")
            #expect(error?.isOutcomeUnknown == false)
            #expect(orders.map(\.id) == ["A1"])
            #expect(orders.map(\.status) == [.confirmed])
            #expect(try fileNames(in: stagingDirectory) == [])
        }
    }

    /// 驗證商品識別碼是小寫的訂單，讀出後原樣存回會成功，保存的日期與識別碼不變
    ///
    /// - Throws: 建立或使用共用資料庫失敗時丟出錯誤
    @Test
    func saveOrder_讀出後原樣存回_成功且日期與識別碼不變() async throws {
        try await SharedLedgerTestSupport.withLedger { environment in
            // Given
            let ledger = KotlinReference(environment.object.orderLedger())
            let service = SharedOrderTestAccess(
                environment: environment,
                makeUUID: { UUID() }
            ).service
            let itemID = "0f8fad5b-d9cb-469f-a165-70867728950e"
            let item = SharedData.RawOrderItem(id: itemID, name: "商品", quantity: 1, unitPrice: "1")
            _ = try await ledger.object.createOrder(
                order: SharedData.StagedOrder(
                    order: .fixture(id: "A1", dateEpochMillis: 1_000, items: [item]),
                    stagedPhotoPaths: []
                )
            )
            let read = try #require(try await service.fetchOrders().first)

            // When
            try await service.saveOrder(read, read)

            // Then
            guard case .loaded(let stored) = try await ledger.object.fetchOrders()
                .sealedType() else {
                Issue.record("讀不出存回的訂單")
                return
            }
            #expect(read.items.map(\.id.uuidString) == [itemID.uppercased()])
            #expect(stored.value.orders.map(\.dateEpochMillis) == [1_000])
            #expect(stored.value.orders.flatMap(\.items).map(\.id) == [itemID])
        }
    }

    // spectra-scenario: persistence-error-contract / A save conflict remains a semantic error
    // spectra-scenario: shared-ledger-database / Saving with an outdated base
    /// 驗證讀取之後類別改名，以讀到的內容為基底存檔時丟出內容衝突並帶目前內容，不寫入也不寫回
    ///
    /// - Throws: 建立或使用共用資料庫失敗時丟出錯誤
    @Test
    func saveOrder_基底的類別已經改名_丟出衝突並帶目前內容() async throws {
        try await SharedLedgerTestSupport.withWriteBackRecorder { environment, recorder in
            // Given
            let service = SharedOrderTestAccess(
                environment: environment,
                makeUUID: { UUID() }
            ).service
            let lookups = SharedLookupTestAccess(environment: environment).service
            _ = try await lookups.addItem(
                .category,
                LookupItemAddition(name: "Snacks", flags: .none)
            )
            try await service.createOrder(
                OrderServiceTestSupport.makeOrder(id: "A0001", categories: ["Snacks"])
            )
            let base = try #require(try await service.fetchOrders().first)
            _ = try await lookups.renameItem(
                .category,
                LookupItemRename(oldName: "Snacks", newName: "Food")
            )
            let stored = try #require(try await service.fetchOrders().first)
            let operationCount = recorder.operations.count

            // When
            let error = await #expect(throws: OrderError.self) {
                try await service.saveOrder(base.rebuilt(notes: "新備註"), base)
            }

            // Then
            guard case .conflict(let current) = error else {
                Issue.record("預期內容衝突，實際是 \(String(describing: error))")
                return
            }
            let currentOrder = try #require(current)
            #expect(currentOrder.categories == ["Food"])
            #expect(difference(between: [currentOrder], and: [stored]) == nil)
            let remaining = try await service.fetchOrders()
            #expect(difference(between: remaining, and: [stored]) == nil)
            #expect(recorder.operations.count == operationCount)
        }
    }

    // spectra-scenario: persistence-error-contract / A save of a deleted order remains a semantic error
    // spectra-scenario: order-write-integrity / Update intent does not insert
    // spectra-scenario: shared-ledger-database / Saving an order that was deleted
    /// 驗證讀取之後訂單被刪除時丟出不帶目前內容的衝突，不重新新增也不寫回
    ///
    /// - Throws: 建立或使用共用資料庫失敗時丟出錯誤
    @Test
    func saveOrder_訂單已經刪除_丟出衝突而不重新新增() async throws {
        try await SharedLedgerTestSupport.withWriteBackRecorder { environment, recorder in
            // Given
            let service = SharedOrderTestAccess(
                environment: environment,
                makeUUID: { UUID() }
            ).service
            try await service.createOrder(OrderServiceTestSupport.makeOrder(id: "A0001"))
            let base = try #require(try await service.fetchOrders().first)
            try await service.removeOrder("A0001")
            let operationCount = recorder.operations.count

            // When
            let error = await #expect(throws: OrderError.self) {
                try await service.saveOrder(base.rebuilt(notes: "新備註"), base)
            }

            // Then
            guard case .conflict(let current) = error else {
                Issue.record("預期內容衝突，實際是 \(String(describing: error))")
                return
            }
            #expect(current == nil)
            #expect(try await service.fetchOrders().isEmpty)
            #expect(recorder.operations.count == operationCount)
        }
    }

    /// 驗證基底過時時換照片的存檔不換掉照片、不寫回，也不留下暫存檔
    ///
    /// - Throws: 建立或使用共用資料庫失敗時丟出錯誤
    @Test
    func saveOrderPersistingPhotos_基底過時_照片不變() async throws {
        try await SharedLedgerTestSupport.withWriteBackRecorder { environment, recorder in
            // Given
            let service = SharedOrderTestAccess(
                environment: environment,
                makeUUID: { UUID() }
            ).service
            let stagingDirectory = URL(
                filePath: environment.object.orderLedger().photoStagingDirectory
            )
            try await service.createOrder(
                OrderServiceTestSupport.makeOrder(id: "A0001", photos: [Data([1])])
            )
            let base = try #require(try await service.fetchOrders().first)
            try await service.saveOrder(base.rebuilt(notes: "別處改的"), base)
            let operationCount = recorder.operations.count

            // When
            let error = await #expect(throws: OrderError.self) {
                try await service.saveOrderPersistingPhotos(
                    base.rebuilt(photos: [Data([9])]),
                    base
                )
            }

            // Then
            guard case .conflict(let current) = error else {
                Issue.record("預期內容衝突，實際是 \(String(describing: error))")
                return
            }
            #expect(current?.notes == "別處改的")
            #expect(try await service.fetchOrderPhotos("A0001") == [Data([1])])
            #expect(try fileNames(in: stagingDirectory) == [])
            #expect(recorder.operations.count == operationCount)
        }
    }

    // spectra-scenario: shared-ledger-database / One order of a batch has been merged
    /// 驗證批次中有訂單在畫面不知情時被合併，丟出狀態衝突並帶目前內容，全部不寫入也不寫回
    ///
    /// - Throws: 建立或使用共用資料庫失敗時丟出錯誤
    @Test
    func updateStatus_批次中的訂單剛被合併_整批不寫入() async throws {
        try await SharedLedgerTestSupport.withWriteBackRecorder { environment, recorder in
            // Given
            let service = SharedOrderTestAccess(
                environment: environment,
                makeUUID: { UUID() }
            ).service
            for id in ["A0001", "A0002"] {
                try await service.createOrder(OrderServiceTestSupport.makeOrder(id: id))
            }
            let seen = try await service.fetchOrders().map { SeenOrder($0) }
            let mergedSource = try await service.fetchOrders().filter { $0.id == "A0002" }
            try await service.mergeOrders(
                OrderServiceTestSupport.makeOrder(id: "M0001"),
                mergedSource
            )
            let stored = try await service.fetchOrders()
            let operationCount = recorder.operations.count

            // When
            let error = await #expect(throws: OrderError.self) {
                try await service.updateStatus(seen, .purchased)
            }

            // Then
            guard case .statusConflict(let current) = error else {
                Issue.record("預期狀態衝突，實際是 \(String(describing: error))")
                return
            }
            #expect(current.map(\.id) == ["A0001", "A0002"])
            #expect(current.map(\.status) == [.confirmed, .merged])
            #expect(
                difference(between: current, and: stored.filter { $0.id != "M0001" }) == nil
            )
            let remaining = try await service.fetchOrders()
            #expect(difference(between: remaining, and: stored) == nil)
            #expect(recorder.operations.count == operationCount)
        }
    }

    // spectra-scenario: order-merge / A source order changed after the draft was calculated
    // spectra-scenario: shared-ledger-database / A merge source changed
    /// 驗證合併的來源在讀取之後改過時丟出衝突並帶目前內容，不新增訂單、來源狀態不變也不寫回
    ///
    /// - Throws: 建立或使用共用資料庫失敗時丟出錯誤
    @Test
    func mergeOrders_來源已經改過_丟出衝突並帶目前內容() async throws {
        try await SharedLedgerTestSupport.withWriteBackRecorder { environment, recorder in
            // Given
            let service = SharedOrderTestAccess(
                environment: environment,
                makeUUID: { UUID() }
            ).service
            try await service.createOrder(
                LedgerOrder.fixture(id: "A0001", chargedAmount: 300)
            )
            try await service.createOrder(
                LedgerOrder.fixture(id: "A0002", chargedAmount: 200)
            )
            let sources = try await service.fetchOrders()
            let second = try #require(sources.first { $0.id == "A0002" })
            try await service.saveOrder(second.rebuilt(chargedAmount: 250), second)
            let stored = try await service.fetchOrders()
            let operationCount = recorder.operations.count

            // When
            let error = await #expect(throws: OrderError.self) {
                try await service.mergeOrders(
                    OrderServiceTestSupport.makeOrder(id: "M0001"),
                    sources
                )
            }

            // Then
            guard case .mergeSourcesChanged(let current) = error else {
                Issue.record("預期來源衝突，實際是 \(String(describing: error))")
                return
            }
            #expect(current.map(\.id) == ["A0001", "A0002"])
            #expect(current.map(\.chargedAmount) == [300, 250])
            #expect(difference(between: current, and: stored) == nil)
            let remaining = try await service.fetchOrders()
            #expect(difference(between: remaining, and: stored) == nil)
            #expect(recorder.operations.count == operationCount)
        }
    }

    // spectra-scenario: shared-ledger-database / An update after another field changed
    /// 驗證其他欄位改過之後只改狀態，回傳與保存的內容帶著新狀態與別處改的備註
    ///
    /// - Throws: 建立或使用共用資料庫失敗時丟出錯誤
    @Test
    func updateStatus_其他欄位改過之後_只改狀態() async throws {
        try await withService { service in
            // Given
            try await service.createOrder(OrderServiceTestSupport.makeOrder(id: "A0001"))
            let original = try #require(try await service.fetchOrders().first)
            try await service.saveOrder(original.rebuilt(notes: "別處改的"), original)

            // When
            let updated = try await service.updateStatus([SeenOrder(original)], .purchased)

            // Then
            let stored = try await service.fetchOrders()
            #expect(updated.map(\.status) == [.purchased])
            #expect(updated.map(\.notes) == ["別處改的"])
            #expect(difference(between: updated, and: stored) == nil)
        }
    }

    // spectra-scenario: shared-ledger-database / Status and receipt status change at the same time
    /// 驗證同時改狀態與收款狀態時，保存的訂單帶著兩項改動
    ///
    /// - Throws: 建立或使用共用資料庫失敗時丟出錯誤
    @Test
    func updateReceiptStatus_和改狀態同時進行_兩項改動都保存() async throws {
        try await withService { service in
            // Given
            try await service.createOrder(OrderServiceTestSupport.makeOrder(id: "A0001"))
            let seen = SeenOrder(id: "A0001", status: .confirmed)

            // When
            async let statusUpdate = service.updateStatus([seen], .purchased)
            async let receiptUpdate = service.updateReceiptStatus(seen, .received)
            _ = try await (statusUpdate, receiptUpdate)

            // Then
            let stored = try #require(try await service.fetchOrders().first)
            #expect(stored.status == .purchased)
            #expect(stored.paymentReceiptStatus == .received)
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
            let readCount = LockedValue(0)
            var access = SharedOrderTestAccess(environment: environment, makeUUID: { UUID() })
            access.photoReader.readFile = { url in
                let isFirstRead = readCount.withValue { count in
                    count += 1
                    return count == 1
                }
                if isFirstRead {
                    throw CocoaError(.fileReadNoSuchFile)
                }
                return try Data(contentsOf: url)
            }
            let service = access.service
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
            let readCount = LockedValue(0)
            var access = SharedOrderTestAccess(environment: environment, makeUUID: { UUID() })
            access.photoReader.readFile = { _ in
                readCount.withValue { $0 += 1 }
                throw CocoaError(.fileReadNoPermission)
            }
            let service = access.service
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

    // spectra-scenario: primary-store-switch / Opening an order whose photo file is damaged
    /// 驗證只有照片檔讀不出來時才要求補回，資料庫失敗時不要求
    ///
    /// - Parameter failure: 讀取照片失敗的原因
    /// - Throws: 建立或使用共用資料庫、或刪除照片檔失敗時丟出錯誤
    @Test("只有照片檔讀不出來時才要求補回", arguments: PhotoReadFailure.allCases)
    func fetchOrderPhotos_讀取失敗_只有照片檔讀不出來才要求補回(
        failure: PhotoReadFailure
    ) async throws {
        try await SharedLedgerTestSupport.withLedger { environment in
            // Given
            let log = EventLog()
            var access = SharedOrderTestAccess(
                environment: environment,
                makeUUID: { UUID() },
                requestPhotoRepair: { log.append("補回 \($0)") }
            )
            if failure == .fileUnreadable {
                access.photoReader.readFile = { _ in throw CocoaError(.fileReadNoPermission) }
            }
            let service = access.service
            let photo = Data([1])
            try await service.createOrder(
                OrderServiceTestSupport.makeOrder(id: "A1", photos: [photo])
            )
            switch failure {
            case .fileMissing:
                let stagingPath = environment.object.orderLedger().photoStagingDirectory
                try FileManager.default.removeItem(
                    at: URL(filePath: stagingPath).deletingLastPathComponent()
                        .appending(path: photo.sha256)
                )

            case .databaseClosed:
                try await environment.object.close()

            case .fileUnreadable:
                break
            }

            // When
            let error = await #expect(throws: PersistenceError.self) {
                try await service.fetchOrderPhotos("A1")
            }

            // Then
            #expect(error?.resultCode == failure.resultCode)
            #expect(log.events == failure.repairRequests)
        }
    }

    /// 驗證呼叫端取消讀取照片時不要求補回；取消來不及中斷時照樣讀到內容
    ///
    /// - Throws: 建立或使用共用資料庫失敗時丟出錯誤
    @Test
    func fetchOrderPhotos_呼叫端已經取消_不要求補回() async throws {
        try await SharedLedgerTestSupport.withLedger { environment in
            // Given
            let log = EventLog()
            let service = SharedOrderTestAccess(
                environment: environment,
                makeUUID: { UUID() },
                requestPhotoRepair: { log.append("補回 \($0)") }
            ).service
            let photos = [Data([1])]
            try await service.createOrder(OrderServiceTestSupport.makeOrder(id: "A1", photos: photos))

            // When
            let reading = Task {
                withUnsafeCurrentTask { $0?.cancel() }
                return try await service.fetchOrderPhotos("A1")
            }
            let result = await reading.result

            // Then
            switch result {
            case .success(let loadedPhotos):
                #expect(loadedPhotos == photos)

            case .failure(let error):
                #expect((error as? PersistenceError)?.resultCode == "interrupted")
            }
            #expect(log.events.isEmpty)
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
            let service = SharedOrderTestAccess(
                environment: environment,
                makeUUID: { UUID() }
            ).service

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
            let service = SharedOrderTestAccess(
                environment: environment,
                makeUUID: { UUID() }
            ).service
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

extension SharedOrderLedgerTests {

    /// 新增訂單的操作
    enum Insertion: CaseIterable, Sendable {

        /// 新增一筆訂單
        case createOrder

        /// 合併訂單
        case mergeOrders
    }

    /// 讀取照片失敗的原因
    enum PhotoReadFailure: CaseIterable, Sendable {

        /// 照片檔不在
        case fileMissing

        /// 照片檔在，但讀不出內容
        case fileUnreadable

        /// 資料庫已經關閉
        case databaseClosed
    }
}

private extension SharedOrderLedgerTests.Insertion {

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

private extension SharedOrderLedgerTests.PhotoReadFailure {

    /// 預期的失敗代碼
    var resultCode: String {
        switch self {
        case .fileMissing, .fileUnreadable:
            return "photoFileUnreadable"

        case .databaseClosed:
            return "databaseUnavailable"
        }
    }

    /// 預期收到的補回要求
    var repairRequests: [String] {
        switch self {
        case .fileMissing, .fileUnreadable:
            return ["補回 A1"]

        case .databaseClosed:
            return []
        }
    }
}

// MARK: - Private Method

private extension SharedOrderLedgerTests {

    /// 以空的共用資料庫執行測試
    ///
    /// - Parameter body: 使用訂單 Service 的測試，另外收到照片的暫存目錄
    /// - Throws: 建立或刪除共用資料庫、或 `body` 失敗時丟出錯誤
    func withService(_ body: (OrderService, URL) async throws -> Void) async throws {
        try await SharedLedgerTestSupport.withLedger { environment in
            let access = SharedOrderTestAccess(environment: environment, makeUUID: { UUID() })
            let stagingPath = environment.object.orderLedger().photoStagingDirectory
            try await body(access.service, URL(filePath: stagingPath))
        }
    }

    /// 以空的共用資料庫執行測試
    ///
    /// - Parameter body: 使用訂單 Service 的測試
    /// - Throws: 建立或刪除共用資料庫、或 `body` 失敗時丟出錯誤
    func withService(_ body: (OrderService) async throws -> Void) async throws {
        try await withService { service, _ in try await body(service) }
    }

    /// 比較兩組訂單的內容，不含照片與每次讀取都重新產生的識別值
    ///
    /// - Parameters:
    ///   - orders: 第一組訂單
    ///   - otherOrders: 第二組訂單
    /// - Returns: 差異，相同時為 `nil`
    func difference(
        between orders: [LedgerOrder],
        and otherOrders: [LedgerOrder]
    ) -> ReturnedContentDifference? {
        ReturnedContent(orders: orders.sorted { $0.id < $1.id })
            .difference(from: ReturnedContent(orders: otherOrders.sorted { $0.id < $1.id }))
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
