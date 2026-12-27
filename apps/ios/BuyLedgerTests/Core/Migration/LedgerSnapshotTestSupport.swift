//
//  LedgerSnapshotTestSupport.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/24.
//

import BuyLedgerShared
import BuyLedgerSharedData
import Foundation
import SwiftData

@testable import BuyLedger

/// 測試讀出兩個資料庫的快照與 checksum
enum LedgerSnapshotTestSupport {

}

// MARK: - Internal Method

extension LedgerSnapshotTestSupport {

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
