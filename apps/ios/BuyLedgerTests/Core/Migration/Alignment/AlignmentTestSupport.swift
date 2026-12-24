//
//  AlignmentTestSupport.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/24.
//

import BuyLedgerShared
import BuyLedgerSharedData
import BuyLedgerSharedMigration
import Foundation
import SwiftData
import Testing

@testable import BuyLedger

/// 補照片、對齊與找差異的測試共用的準備與查詢
enum AlignmentTestSupport {

}

// MARK: - Internal Method

extension AlignmentTestSupport {

    /// 把訂單連同照片寫進共用資料庫
    ///
    /// - Parameters:
    ///   - orders: 要寫入的訂單
    ///   - environment: 共用物件
    /// - Throws: 寫入失敗時丟出 `PersistenceError`
    static func saveSharedOrders(
        _ orders: [LedgerOrder],
        in environment: KotlinReference<SharedEnvironment>
    ) async throws {
        let adapter = SharedOrderAdapter(environment: environment, makeUUID: { UUID() })
        try await adapter.service.saveOrders(orders)
    }

    /// 在共用資料庫新增商品類別
    ///
    /// - Parameters:
    ///   - names: 類別名稱
    ///   - environment: 共用物件
    /// - Throws: 呼叫失敗，或被拒絕而沒有寫入時丟出錯誤
    static func addSharedCategories(
        _ names: [String],
        in environment: KotlinReference<SharedEnvironment>
    ) async throws {
        for name in names {
            try await writeSharedLookup {
                try await environment.object.lookupLedger().addItem(
                    kind: .CATEGORY,
                    name: name,
                    isCardless: false,
                    isBankTransfer: false
                )
            }
        }
    }

    /// 執行一次共用資料庫主檔的寫入
    ///
    /// - Parameter operation: 呼叫共用模組的操作
    /// - Throws: 呼叫失敗，或被拒絕而沒有寫入時丟出錯誤
    static func writeSharedLookup(
        _ operation: () async throws -> any SharedData.CatalogWriteResult
    ) async throws {
        guard case .written = try await operation().sealedType() else {
            throw TestErrors.makeUnderlyingError(message: "沒有寫入共用資料庫的主檔")
        }
    }

    /// 讀出共用資料庫的快照
    ///
    /// - Parameter environment: 共用物件
    /// - Returns: 快照
    /// - Throws: 讀取失敗時丟出錯誤
    static func takeSnapshot(
        of environment: KotlinReference<SharedEnvironment>
    ) async throws -> KotlinReference<SharedData.LedgerSnapshot> {
        let result = try await environment.object.ledgerInspector().takeSnapshot()
        guard case .loaded(let loaded) = result.sealedType() else {
            throw TestErrors.makeUnderlyingError(message: "讀不出共用資料庫的快照")
        }
        return KotlinReference(loaded.value.snapshot)
    }

    /// 共用資料庫的照片檔位置
    ///
    /// - Parameters:
    ///   - photo: 照片的內容
    ///   - environment: 共用物件
    /// - Returns: 照片檔的位置
    static func sharedPhotoURL(
        of photo: Data,
        in environment: KotlinReference<SharedEnvironment>
    ) -> URL {
        URL(filePath: environment.object.ledgerInspector().photoStagingDirectory)
            .deletingLastPathComponent()
            .appending(path: photo.sha256)
    }

    /// 讀出共用資料庫記錄的問題
    ///
    /// - Parameter environment: 共用物件
    /// - Returns: 依記錄順序的問題
    /// - Throws: 讀取失敗時丟出錯誤
    static func recordedIssues(
        in environment: KotlinReference<SharedEnvironment>
    ) async throws -> [MigrationIssue] {
        let status = try #require(try await environment.object.migrationLedger().status())
        return SharedLedgerStatus(status).issues
    }

    /// 讀過每張照片的內容後計算共用資料庫的 checksum
    ///
    /// - Parameters:
    ///   - snapshot: 共用資料庫的快照
    ///   - environment: 共用物件
    /// - Returns: checksum，有照片遺失或毀損時為 `nil`
    /// - Throws: 沒有檢查完時丟出錯誤
    static func sharedChecksum(
        of snapshot: KotlinReference<SharedData.LedgerSnapshot>,
        in environment: KotlinReference<SharedEnvironment>
    ) async throws -> String? {
        let inspector = KotlinReference(environment.object.ledgerInspector())
        let result = try await inspector.object.checkPhotos(
            snapshot: snapshot.object,
            check: .CONTENT
        )
        guard case .checked(let checked) = result.sealedType() else {
            throw TestErrors.makeUnderlyingError(message: "沒有檢查完共用資料庫的照片")
        }
        let report = try await inspector.object.report(
            snapshot: snapshot.object,
            damagedPhotos: checked.value.damagedPhotos
        )
        return report.checksum
    }

    /// 計算 SwiftData 的 checksum，訂單包含照片
    ///
    /// - Parameter database: SwiftData 的帳本
    /// - Returns: checksum
    /// - Throws: 讀取失敗時丟出 `PersistenceError`
    static func legacyChecksum(of database: BuyLedgerDatabase) async throws -> String {
        try await database.read { context throws(PersistenceError) -> String in
            var snapshot = try LegacyLedgerSnapshot(context: context)
            let records = try PersistenceError.mapFetch {
                try context.fetch(FetchDescriptor<OrderRecord>())
            }
            snapshot.orders = records.map { record in
                var order = LegacyOrder(record)
                order.photoHashes = record.photos.map(\.sha256)
                return order
            }
            return LedgerDatasetChecksum(snapshot: snapshot).report().checksum
        }
    }
}
