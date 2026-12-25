//
//  SharedOrderTestAccess.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/24.
//

import BuyLedgerShared
import BuyLedgerSharedData
import Foundation

@testable import BuyLedger

/// 測試準備與讀回共用資料庫的訂單，以 `OrderService` 的操作呼叫共用模組的讀寫入口
struct SharedOrderTestAccess: Sendable {

    // MARK: - Properties

    /// 讀取照片檔的方式
    var photoReader = SharedPhotoReader()

    /// 讀取全部訂單的方式，和正式程式相同
    private let reader: SharedOrderReader

    /// 共用模組的訂單讀寫
    private let ledger: KotlinReference<SharedData.OrderLedger>

    /// 放照片暫存檔的地方
    private let photoStaging: SharedPhotoStaging

    /// 執行寫入的方式
    private let writeRunner: SharedWriteRunner

    /// 讀不出一筆訂單的照片時，要求由另一個資料庫補回
    private let requestPhotoRepair: LedgerMirroring.RequestPhotoRepair

    // MARK: - Init

    /// 以共用模組的物件建立
    ///
    /// - Parameters:
    ///   - environment: 共用模組的物件
    ///   - makeUUID: 產生照片暫存檔的檔名
    ///   - writeRunner: 執行寫入的方式
    ///   - requestPhotoRepair: 讀不出一筆訂單的照片時，要求由另一個資料庫補回
    init(
        environment: KotlinReference<SharedEnvironment>,
        makeUUID: @escaping @Sendable () -> UUID,
        writeRunner: SharedWriteRunner,
        requestPhotoRepair: @escaping LedgerMirroring.RequestPhotoRepair
    ) {
        reader = SharedOrderReader(environment: environment)
        ledger = KotlinReference(environment.object.orderLedger())
        photoStaging = SharedPhotoStaging(
            directory: URL(filePath: ledger.object.photoStagingDirectory),
            makeUUID: makeUUID
        )
        self.writeRunner = writeRunner
        self.requestPhotoRepair = requestPhotoRepair
    }

    /// 以不處理讀不懂的寫入結果的方式建立，測試只在意寫入本身時使用
    ///
    /// - Parameters:
    ///   - environment: 共用物件
    ///   - makeUUID: 產生照片暫存檔的檔名
    ///   - requestPhotoRepair: 收到補回照片的要求時執行的動作
    init(
        environment: KotlinReference<SharedEnvironment>,
        makeUUID: @escaping @Sendable () -> UUID,
        requestPhotoRepair: @escaping LedgerMirroring.RequestPhotoRepair = { _ in }
    ) {
        self.init(
            environment: environment,
            makeUUID: makeUUID,
            writeRunner: .untracked,
            requestPhotoRepair: requestPhotoRepair
        )
    }
}

// MARK: - Computed Properties

extension SharedOrderTestAccess {

    /// 讀寫共用資料庫的訂單 Service
    var service: OrderService {
        OrderService(
            fetchOrders: reader.fetchOrders,
            createOrder: { order throws(OrderError) in
                try await writeRunner.run { () async throws(OrderError) in
                    try await createOrder(order)
                }
            },
            saveOrder: { order, base throws(OrderError) in
                try await writeRunner.run { () async throws(OrderError) in
                    try await saveOrder(order, base: base)
                }
            },
            fetchOrderPhotos: fetchOrderPhotos,
            saveOrderPersistingPhotos: { order, base throws(OrderError) in
                try await writeRunner.run { () async throws(OrderError) in
                    try await saveOrderPersistingPhotos(order, base: base)
                }
            },
            updateStatus: { orders, status throws(OrderError) in
                try await writeRunner.run { () async throws(OrderError) in
                    try await updateStatus(of: orders, to: status)
                }
            },
            updateReceiptStatus: { order, status throws(OrderError) in
                try await writeRunner.run { () async throws(OrderError) in
                    try await updateReceiptStatus(of: order, to: status)
                }
            },
            removeOrder: { id throws(PersistenceError) in
                try await writeRunner.run { () async throws(PersistenceError) in
                    try await removeOrder(id: id)
                }
            },
            mergeOrders: { newOrder, sources throws(OrderError) in
                try await writeRunner.run { () async throws(OrderError) in
                    try await mergeOrders(sources, into: newOrder)
                }
            }
        )
    }
}

// MARK: - Private Method

private extension SharedOrderTestAccess {

    /// 讀取一筆訂單的照片；照片檔讀不出來時要求補回，使用者重試就讀得到
    ///
    /// - Parameter id: 訂單編號
    /// - Returns: 保持儲存順序的照片；訂單不存在時為空陣列
    /// - Throws: 有任何一張照片讀不出來時丟出 `.fetchFailed(underlying: SharedLedgerError)`
    func fetchOrderPhotos(id: LedgerOrder.ID) async throws(PersistenceError) -> [Data] {
        do throws(SharedLedgerError) {
            if let photos = try await readPhotos(ofOrder: id) {
                return photos
            }
            // 取得檔案位置之後照片可能剛好被換掉，舊檔案已經刪除，重新取得位置再讀一次
            if let photos = try await readPhotos(ofOrder: id) {
                return photos
            }
            throw .photoFileUnreadable
        } catch {
            // 每日的比對只看照片大小，讀到才知道內容毀損
            if error == .photoFileUnreadable {
                await requestPhotoRepair(id)
            }
            throw .fetchFailed(underlying: error)
        }
    }

    /// 取得一筆訂單的照片檔位置並讀出內容
    ///
    /// - Parameter id: 訂單編號
    /// - Returns: 保持儲存順序的照片；取得位置之後有任何一個檔案讀不出來，或內容和紀錄不同時為 `nil`
    /// - Throws: 照片檔不在或大小和紀錄不同時丟出 `.photoFileUnreadable`，
    ///   其他取不到位置的原因丟出對應的 `SharedLedgerError`
    func readPhotos(ofOrder id: LedgerOrder.ID) async throws(SharedLedgerError) -> [Data]? {
        let result = try await SharedLedgerError.mapCall {
            try await ledger.object.fetchOrderPhotos(orderId: id)
        }
        switch result.sealedType() {
        case .loaded(let result):
            return photoReader.readPhotos(result.value.photos)

        case .failed(let result):
            guard result.value.failure.kind != .PHOTO_CORRUPTION else {
                throw .photoFileUnreadable
            }
            throw SharedLedgerError(result.value.failure)
        }
    }

    /// 新增一筆訂單，編號已存在時不覆蓋
    ///
    /// - Parameter order: 要新增的訂單
    /// - Throws: 編號已存在時丟出 `.identifierCollision(id:)`；
    ///   其他失敗丟出 `.storage(.saveFailed(underlying: SharedLedgerError))`
    func createOrder(_ order: LedgerOrder) async throws(OrderError) {
        let result: any SharedData.OrderCreationResult
        do throws(SharedLedgerError) {
            result = try await withStagedOrder(order) { order throws(SharedLedgerError) in
                try await SharedLedgerError.mapCall {
                    try await ledger.object.createOrder(order: order.object)
                }
            }
        } catch {
            throw .storage(.saveFailed(underlying: error))
        }

        switch result.sealedType() {
        case .created:
            return

        case .identifierCollision(let result):
            throw .identifierCollision(id: result.value.orderId)

        case .failed(let result):
            throw .storage(.saveFailed(underlying: SharedLedgerError(result.value.failure)))
        }
    }

    /// 建立合併訂單並標記來源訂單
    ///
    /// - Parameters:
    ///   - sources: 計算合併結果時讀到的來源訂單
    ///   - newOrder: 合併後要新增的訂單
    /// - Throws: 編號已存在時丟出 `.identifierCollision(id:)`；
    ///   來源訂單已經改過或刪除時丟出 `.mergeSourcesChanged(current:)`；
    ///   其他失敗丟出 `.storage(.saveFailed(underlying: SharedLedgerError))`
    func mergeOrders(
        _ sources: [LedgerOrder],
        into newOrder: LedgerOrder
    ) async throws(OrderError) {
        let result: any SharedData.OrderMergeResult
        do throws(SharedLedgerError) {
            let sources = try sources.map { source throws(SharedLedgerError) in
                try convert(source)
            }
            result = try await withStagedOrder(newOrder) { order throws(SharedLedgerError) in
                try await SharedLedgerError.mapCall {
                    try await ledger.object.mergeOrders(
                        newOrder: order.object,
                        sources: sources.map(\.object)
                    )
                }
            }
        } catch {
            throw .storage(.saveFailed(underlying: error))
        }

        switch result.sealedType() {
        case .created:
            return

        case .identifierCollision(let result):
            throw .identifierCollision(id: result.value.orderId)

        case .sourcesChanged(let result):
            throw .mergeSourcesChanged(current: try decodeUnwritten(result.value.current))

        case .failed(let result):
            throw .storage(.saveFailed(underlying: SharedLedgerError(result.value.failure)))
        }
    }

    /// 更新訂單，保留已存照片
    ///
    /// - Parameters:
    ///   - order: 要更新的訂單；照片不會寫入，也不寫成暫存檔
    ///   - base: 編輯前讀到的訂單
    /// - Throws: 目前保存的內容和 `base` 不同時丟出 `.conflict(current:)`；
    ///   其他失敗丟出 `.storage(.saveFailed(underlying: SharedLedgerError))`
    func saveOrder(_ order: LedgerOrder, base: LedgerOrder) async throws(OrderError) {
        let result: any SharedData.OrderSaveResult
        do throws(SharedLedgerError) {
            let base = try convert(base)
            let order = try stagedOrder(order, photoPaths: [])
            result = try await SharedLedgerError.mapCall {
                try await ledger.object.saveOrder(order: order.object, base: base.object)
            }
        } catch {
            throw .storage(.saveFailed(underlying: error))
        }
        try requireSaved(result)
    }

    /// 更新訂單並以傳入照片覆蓋已存照片
    ///
    /// - Parameters:
    ///   - order: 要更新的訂單與完整照片集合
    ///   - base: 編輯前讀到的訂單
    /// - Throws: 目前保存的內容和 `base` 不同時丟出 `.conflict(current:)`；
    ///   其他失敗丟出 `.storage(.saveFailed(underlying: SharedLedgerError))`
    func saveOrderPersistingPhotos(
        _ order: LedgerOrder,
        base: LedgerOrder
    ) async throws(OrderError) {
        let result: any SharedData.OrderSaveResult
        do throws(SharedLedgerError) {
            let base = try convert(base)
            result = try await withStagedOrder(order) { order throws(SharedLedgerError) in
                try await SharedLedgerError.mapCall {
                    try await ledger.object.saveOrderPersistingPhotos(
                        order: order.object,
                        base: base.object
                    )
                }
            }
        } catch {
            throw .storage(.saveFailed(underlying: error))
        }
        try requireSaved(result)
    }

    /// 只更新訂單狀態
    ///
    /// - Parameters:
    ///   - orders: 要更新的訂單與畫面上的狀態
    ///   - status: 新的狀態
    /// - Returns: 更新後的訂單，依傳入的順序且不含照片
    /// - Throws: 有訂單在畫面不知情時被合併時丟出 `.statusConflict(current:)`；
    ///   其他失敗丟出 `.storage(.saveFailed(underlying: SharedLedgerError))`
    func updateStatus(
        of orders: [SeenOrder],
        to status: OrderStatus
    ) async throws(OrderError) -> [LedgerOrder] {
        try await update {
            try await ledger.object.updateStatus(
                orders: orders.map(convert),
                status: status.rawValue
            )
        }
    }

    /// 只更新一筆訂單的收款狀態
    ///
    /// - Parameters:
    ///   - order: 要更新的訂單與畫面上的狀態
    ///   - status: 新的收款狀態
    /// - Returns: 更新後的訂單，不含照片；訂單已不存在時為空陣列
    /// - Throws: 訂單在畫面不知情時被合併時丟出 `.statusConflict(current:)`；
    ///   其他失敗丟出 `.storage(.saveFailed(underlying: SharedLedgerError))`
    func updateReceiptStatus(
        of order: SeenOrder,
        to status: PaymentReceiptStatus
    ) async throws(OrderError) -> [LedgerOrder] {
        try await update {
            try await ledger.object.updateReceiptStatus(
                order: convert(order),
                receiptStatus: status.rawValue
            )
        }
    }

    /// 執行一次只更新單一欄位的操作
    ///
    /// - Parameter operation: 呼叫共用模組的操作
    /// - Returns: 更新後的訂單，不含照片
    /// - Throws: 有訂單在畫面不知情時被合併時丟出 `.statusConflict(current:)`；已經寫入而讀不懂結果時丟出
    ///   `.storage(.saveFailed(underlying: SharedLedgerError.committedWithUnreadableResult))`；
    ///   其他失敗丟出 `.storage(.saveFailed(underlying: SharedLedgerError))`
    func update(
        _ operation: () async throws(any Error) -> any SharedData.OrderUpdateResult
    ) async throws(OrderError) -> [LedgerOrder] {
        let result: any SharedData.OrderUpdateResult
        do throws(SharedLedgerError) {
            result = try await SharedLedgerError.mapCall(operation)
        } catch {
            throw .storage(.saveFailed(underlying: error))
        }

        switch result.sealedType() {
        case .updated(let result):
            do throws(SharedLedgerError) {
                return try decode(result.value.orders)
            } catch {
                let error = SharedLedgerError.committedWithUnreadableResult(
                    diagnosticCode: error.resultCode
                )
                throw .storage(.saveFailed(underlying: error))
            }

        case .conflict(let result):
            throw .statusConflict(current: try decodeUnwritten(result.value.current))

        case .failed(let result):
            throw .storage(.saveFailed(underlying: SharedLedgerError(result.value.failure)))
        }
    }

    /// 確認整筆更新已經寫入
    ///
    /// - Parameter result: 共用模組的結果
    /// - Throws: 目前保存的內容和編輯前不同時丟出 `.conflict(current:)`；
    ///   其他失敗丟出 `.storage(.saveFailed(underlying: SharedLedgerError))`
    func requireSaved(_ result: any SharedData.OrderSaveResult) throws(OrderError) {
        switch result.sealedType() {
        case .saved:
            return

        case .conflict(let result):
            let current = try decodeUnwritten(result.value.current.map { [$0] } ?? [])
            throw .conflict(current: current.first)

        case .failed(let result):
            throw .storage(.saveFailed(underlying: SharedLedgerError(result.value.failure)))
        }
    }

    /// 刪除一筆訂單
    ///
    /// - Parameter id: 要刪除的訂單編號；不存在時不變更資料
    /// - Throws: 寫入失敗時丟出 `.saveFailed(underlying: SharedLedgerError)`
    func removeOrder(id: LedgerOrder.ID) async throws(PersistenceError) {
        do throws(SharedLedgerError) {
            try await SharedLedgerError.mapWrite {
                try await ledger.object.removeOrder(orderId: id)
            }
        } catch {
            throw .saveFailed(underlying: error)
        }
    }

    /// 把照片寫成暫存檔，連同訂單交給一次操作
    ///
    /// - Parameters:
    ///   - order: 要寫入的訂單
    ///   - operation: 使用訂單與暫存檔的操作
    /// - Returns: 操作的結果
    /// - Throws: 訂單存不進共用資料庫或寫不出暫存檔時丟出 `.failed(diagnosticCode:)`，
    ///   否則丟出操作本身的錯誤
    func withStagedOrder<Value>(
        _ order: LedgerOrder,
        _ operation: (
            KotlinReference<SharedData.StagedOrder>
        ) async throws(SharedLedgerError) -> Value
    ) async throws(SharedLedgerError) -> Value {
        try await photoStaging.withFiles(for: [order.photos]) {
            photoPaths throws(SharedLedgerError) in
            try await operation(try stagedOrder(order, photoPaths: photoPaths.flatMap(\.self)))
        }
    }

    /// 組成交給共用模組的訂單，經過的轉換和匯入相同
    ///
    /// - Parameters:
    ///   - order: 訂單
    ///   - photoPaths: 照片暫存檔的路徑
    /// - Returns: 交給共用模組的訂單
    /// - Throws: 有存不進共用資料庫的值時丟出 `.failed(diagnosticCode:)`
    func stagedOrder(
        _ order: LedgerOrder,
        photoPaths: [String]
    ) throws(SharedLedgerError) -> KotlinReference<SharedData.StagedOrder> {
        KotlinReference(
            SharedData.StagedOrder(
                order: try convert(order).object,
                stagedPhotoPaths: photoPaths
            )
        )
    }

    /// 轉成共用模組的訂單，經過的轉換和匯入相同
    ///
    /// - Parameter order: 訂單
    /// - Returns: 不含照片的訂單
    /// - Throws: 有存不進共用資料庫的值時丟出 `.failed(diagnosticCode:)`
    func convert(
        _ order: LedgerOrder
    ) throws(SharedLedgerError) -> KotlinReference<SharedData.RawOrder> {
        KotlinReference(
            try LegacyRecordConverter().convert(
                LegacyOrder(OrderRecord(order: order)),
                itemID: \.id
            )
        )
    }

    /// 轉成共用模組的訂單編號與狀態
    ///
    /// - Parameter order: 畫面上的訂單
    /// - Returns: 訂單編號與畫面上的狀態
    func convert(_ order: SeenOrder) -> SharedData.RawSeenOrder {
        SharedData.RawSeenOrder(orderId: order.id, status: order.status.rawValue)
    }

    /// 轉換共用模組交出的訂單
    ///
    /// - Parameter orders: 共用模組交出的訂單
    /// - Returns: 不含照片的訂單，順序不變
    /// - Throws: 有讀不懂的值時丟出 `.failed(diagnosticCode:)`
    func decode(_ orders: [SharedData.RawOrder]) throws(SharedLedgerError) -> [LedgerOrder] {
        try orders.map { order throws(SharedLedgerError) in
            try SharedRecordDecoder().decode(order)
        }
    }

    /// 轉換沒有寫入時交回的目前內容
    ///
    /// - Parameter orders: 目前保存的訂單
    /// - Returns: 不含照片的訂單，順序不變
    /// - Throws: 有讀不懂的值時丟出 `.storage(.saveFailed(underlying: SharedLedgerError))`
    func decodeUnwritten(_ orders: [SharedData.RawOrder]) throws(OrderError) -> [LedgerOrder] {
        do {
            return try decode(orders)
        } catch {
            throw .storage(.saveFailed(underlying: error))
        }
    }
}
