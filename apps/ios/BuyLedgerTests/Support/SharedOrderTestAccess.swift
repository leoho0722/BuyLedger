//
//  SharedOrderTestAccess.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/24.
//

import BuyLedgerShared
import BuyLedgerSharedData
import BuyLedgerSharedDebugSupport
import Foundation

@testable import BuyLedger

/// 測試準備與讀回共用資料庫的訂單
struct SharedOrderTestAccess: Sendable {

    // MARK: - Properties

    /// 讀取全部訂單的方式，和正式程式相同
    private let reader: SharedOrderReader

    /// 讀回照片檔的方式
    private let photoReader: KotlinReference<SharedDebugSupport.LedgerPhotoReader>

    /// 寫入內容的方式
    private let writer: SharedContentTestWriter

    /// 共用模組指定的照片暫存目錄
    private let photoStagingDirectory: URL

    /// 產生照片暫存檔的檔名
    private let makeUUID: @Sendable () -> UUID

    // MARK: - Init

    /// 以共用模組的物件建立
    ///
    /// - Parameters:
    ///   - environment: 共用模組的物件，資料庫要已經開啟
    ///   - makeUUID: 產生照片暫存檔的檔名
    init(
        environment: KotlinReference<SharedEnvironment>,
        makeUUID: @escaping @Sendable () -> UUID
    ) {
        reader = SharedOrderReader(environment: environment)
        photoReader = KotlinReference(makeLedgerPhotoReader(environment: environment.object))
        writer = SharedContentTestWriter(environment: environment)
        photoStagingDirectory = URL(filePath: environment.object.photoStagingDirectory())
        self.makeUUID = makeUUID
    }
}

// MARK: - Nested Types

extension SharedOrderTestAccess {

    /// 讀取照片時的錯誤
    enum PhotoReadError: Error {

        /// 取不到照片檔的位置
        ///
        /// - Parameter reason: 讀取失敗的原因
        case pathsUnavailable(reason: String)
    }
}

// MARK: - Internal Method

extension SharedOrderTestAccess {

    /// 讀取全部訂單
    ///
    /// - Returns: 不含照片的訂單
    /// - Throws: 讀取失敗時丟出 `.fetchFailed(underlying: SharedLedgerError)`
    func fetchOrders() async throws(PersistenceError) -> [LedgerOrder] {
        try await reader.fetchOrders()
    }

    /// 讀取一筆訂單的照片
    ///
    /// - Parameter id: 訂單編號
    /// - Returns: 保持儲存順序的照片；訂單不存在時為空陣列
    /// - Throws: 取不到照片檔的位置時丟出 `PhotoReadError.pathsUnavailable(reason:)`，讀不出檔案時丟出檔案系統的錯誤
    func fetchOrderPhotos(_ id: LedgerOrder.ID) async throws -> [Data] {
        switch try await photoReader.object.readPhotoPaths(orderId: id).sealedType() {
        case .loaded(let result):
            return try result.value.paths.map { try Data(contentsOf: URL(filePath: $0)) }

        case .failed(let result):
            throw PhotoReadError.pathsUnavailable(reason: result.value.reason)
        }
    }

    /// 放進一筆訂單，取代同一個編號原本的內容與全部照片
    ///
    /// - Parameter order: 訂單與完整的照片
    /// - Throws: 寫不出照片暫存檔，或內容沒有寫入時丟出錯誤
    func putOrder(_ order: LedgerOrder) async throws {
        let files = order.photos.map { photo in
            (url: photoStagingDirectory.appending(path: makeUUID().uuidString), photo: photo)
        }
        defer {
            for file in files {
                try? FileManager.default.removeItem(at: file.url) // 寫入成功時檔案已經被移走
            }
        }
        for file in files {
            try file.photo.write(to: file.url)
        }
        try await writer.write { writer in
            try await writer.object.putOrder(
                order: try LegacyRecordConverter().convert(
                    LegacyOrder(OrderRecord(order: order)),
                    itemID: \.id
                ),
                stagedPhotoPaths: files.map(\.url.path)
            )
        }
    }

    /// 依序放進多筆訂單
    ///
    /// - Parameter orders: 訂單與完整的照片
    /// - Throws: 有一筆沒有寫入時丟出錯誤，前面的訂單已經寫入
    func putOrders(_ orders: [LedgerOrder]) async throws {
        for order in orders {
            try await putOrder(order)
        }
    }

    /// 只改一筆訂單的狀態
    ///
    /// - Parameters:
    ///   - id: 訂單編號
    ///   - status: 新的狀態
    /// - Throws: 沒有這筆訂單或內容沒有寫入時丟出錯誤
    func updateStatus(_ id: LedgerOrder.ID, to status: OrderStatus) async throws {
        try await writer.write { writer in
            try await writer.object.updateOrderStatus(
                orderId: id,
                status: status.rawValue
            )
        }
    }

    /// 刪除一筆訂單
    ///
    /// - Parameter id: 訂單編號；不存在時不改變內容
    /// - Throws: 內容沒有寫入時丟出錯誤
    func removeOrder(_ id: LedgerOrder.ID) async throws {
        try await writer.write { writer in
            try await writer.object.removeOrder(orderId: id)
        }
    }
}
