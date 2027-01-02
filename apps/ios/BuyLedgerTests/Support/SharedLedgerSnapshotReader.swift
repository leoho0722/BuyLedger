//
//  SharedLedgerSnapshotReader.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/30.
//

import BuyLedgerShared
import BuyLedgerSharedData
import Foundation

@testable import BuyLedger

/// 測試讀出共用資料庫的快照與 checksum
struct SharedLedgerSnapshotReader {

    // MARK: - Properties

    /// 共用物件
    private let environment: KotlinReference<SharedEnvironment>

    // MARK: - Init

    /// 指定讀寫的對象
    ///
    /// - Parameter environment: 共用物件
    init(environment: KotlinReference<SharedEnvironment>) {
        self.environment = environment
    }
}

// MARK: - Internal Method

extension SharedLedgerSnapshotReader {

    /// 讀出共用資料庫的快照
    ///
    /// - Returns: 快照
    /// - Throws: 讀取失敗時丟出錯誤
    func takeSnapshot() async throws -> KotlinReference<SharedData.LedgerSnapshot> {
        let result = try await environment.object.ledgerInspector().takeSnapshot()
        guard case .loaded(let loaded) = result.sealedType() else {
            throw TestErrors().makeUnderlyingError(message: "讀不出共用資料庫的快照")
        }
        return KotlinReference(loaded.value.snapshot)
    }

    /// 讀過每張照片的內容後計算共用資料庫的 checksum
    ///
    /// - Parameter snapshot: 共用資料庫的快照
    /// - Returns: checksum，有照片遺失或毀損時為 `nil`
    /// - Throws: 沒有檢查完時丟出錯誤
    func sharedChecksum(
        of snapshot: KotlinReference<SharedData.LedgerSnapshot>
    ) async throws -> String? {
        let inspector = KotlinReference(environment.object.ledgerInspector())
        let result = try await inspector.object.checkPhotos(
            snapshot: snapshot.object,
            check: .CONTENT
        )
        guard case .checked(let checked) = result.sealedType() else {
            throw TestErrors().makeUnderlyingError(message: "沒有檢查完共用資料庫的照片")
        }
        let report = try await inspector.object.report(
            snapshot: snapshot.object,
            damagedPhotos: checked.value.damagedPhotos
        )
        return report.checksum
    }
}
