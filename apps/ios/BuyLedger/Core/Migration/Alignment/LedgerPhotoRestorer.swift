//
//  LedgerPhotoRestorer.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/24.
//

import BuyLedgerSharedData
import BuyLedgerSharedMigration
import Foundation

/// 從 SwiftData 找出內容相同的照片，補回共用資料庫遺失或毀損的照片檔；不改動 SwiftData
///
/// - Note: 錯誤統一是 `PersistenceError`：它可以在 `underlying` 保留共用資料庫的代碼，也能保留 SwiftData 的底層錯誤
struct LedgerPhotoRestorer: Sendable {

    // MARK: - Properties

    /// 檢查與補回共用資料庫的照片
    let inspector: KotlinReference<SharedData.LedgerInspector>

    /// 記下補回與找不到的照片
    let ledger: KotlinReference<SharedMigration.MigrationLedger>

    /// SwiftData 的帳本
    let database: any BuyLedgerDatabaseProtocol

    /// 產生照片暫存檔的檔名
    let makeUUID: @Sendable () -> UUID
}

// MARK: - Nested Types

extension LedgerPhotoRestorer {

    /// 補照片的結果
    struct Outcome: Equatable, Sendable {

        /// 補回的照片檔數
        let restoredCount: Int

        /// 每筆訂單仍然找不到的照片雜湊，沒有缺少照片的訂單不在裡面
        let missingPhotos: [LedgerDifference.Key: Set<String>]
    }
}

// MARK: - Internal Method

extension LedgerPhotoRestorer {

    /// 檢查快照引用的每一張照片並補回遺失或毀損的；SwiftData 也沒有的照片記下訂單編號與雜湊後繼續
    ///
    /// - Parameter snapshot: 共用資料庫的快照
    /// - Returns: 補回的張數，以及仍然找不到的照片
    /// - Throws: 沒有檢查完或讀取 SwiftData 失敗時丟出 `.fetchFailed(underlying:)`；
    ///   補不回去或寫不進紀錄時丟出 `.saveFailed(underlying: SharedLedgerError)`
    func restorePhotos(
        in snapshot: KotlinReference<SharedData.LedgerSnapshot>
    ) async throws(PersistenceError) -> Outcome {
        let damagedPhotos: [SharedLedgerReader.DamagedPhoto]
        do throws(SharedLedgerError) {
            damagedPhotos = try await SharedLedgerReader(inspector: inspector)
                .damagedPhotos(in: snapshot, check: .content)
        } catch {
            throw .fetchFailed(underlying: error)
        }
        return try await restore(damagedPhotos)
    }

    /// 補回指定的照片；SwiftData 也沒有的照片記下訂單編號與雜湊後繼續
    ///
    /// - Parameter damagedPhotos: 遺失或毀損的照片
    /// - Returns: 補回的張數，以及仍然找不到的照片
    /// - Throws: 讀取 SwiftData 失敗時丟出 `.fetchFailed(underlying:)`；
    ///   補不回去或寫不進紀錄時丟出 `.saveFailed(underlying: SharedLedgerError)`
    func restore(
        _ damagedPhotos: [SharedLedgerReader.DamagedPhoto]
    ) async throws(PersistenceError) -> Outcome {
        guard !damagedPhotos.isEmpty else {
            return Outcome(restoredCount: 0, missingPhotos: [:])
        }

        // 多筆訂單可以引用同一個照片檔，每個雜湊只需要補一次
        var wantedHashes = Set(damagedPhotos.map(\.sha256))
        var restoredCount = 0
        let damagedOrderIDs = Set(damagedPhotos.map(\.orderID))
        let reader = LegacyLedgerReader(database: database)
        let otherOrderIDs = try await reader.readOrderIDs().subtracting(damagedOrderIDs)
        for orderID in damagedOrderIDs.sorted() + otherOrderIDs.sorted() {
            guard !wantedHashes.isEmpty else {
                break
            }
            let photos = try await reader.readPhotos(ofOrder: orderID, matching: wantedHashes)
            for (sha256, photo) in photos {
                try await restore(photo, sha256: sha256)
                wantedHashes.remove(sha256)
                restoredCount += 1
                if let damagedPhoto = damagedPhotos.first(where: { $0.sha256 == sha256 }) {
                    try await record([damagedPhoto], code: .photoFileRestored)
                }
            }
        }

        let missingPhotos = damagedPhotos.filter { wantedHashes.contains($0.sha256) }
        try await record(missingPhotos, code: .photoFileMissing)
        return Outcome(
            restoredCount: restoredCount,
            missingPhotos: Dictionary(grouping: missingPhotos, by: \.orderID)
                .mapValues { Set($0.map(\.sha256)) }
        )
    }
}

// MARK: - Private Method

private extension LedgerPhotoRestorer {

    /// 把照片寫成暫存檔後交給共用模組，由它確認雜湊並放回照片目錄
    ///
    /// - Parameters:
    ///   - photo: 照片的內容
    ///   - sha256: 照片應有的 SHA-256
    /// - Throws: 寫不出暫存檔或補不回去時丟出 `.saveFailed(underlying: SharedLedgerError)`
    func restore(_ photo: Data, sha256: String) async throws(PersistenceError) {
        let staging = SharedPhotoStaging(
            directory: URL(filePath: inspector.object.photoStagingDirectory),
            makeUUID: makeUUID
        )
        do throws(SharedLedgerError) {
            try await staging.withFiles(for: [[photo]]) { paths throws(SharedLedgerError) in
                for path in paths.joined() {
                    try await SharedLedgerError.mapWrite {
                        try await inspector.object.restorePhoto(sha256: sha256, stagingPath: path)
                    }
                }
            }
        } catch {
            throw .saveFailed(underlying: error)
        }
    }

    /// 把照片記進遷移紀錄，只有訂單編號與雜湊
    ///
    /// - Parameters:
    ///   - photos: 要記下的照片；空陣列不寫入
    ///   - code: 問題的代碼
    /// - Throws: 寫不進去時丟出 `.saveFailed(underlying: SharedLedgerError)`
    func record(
        _ photos: [SharedLedgerReader.DamagedPhoto],
        code: MigrationFindingCode
    ) async throws(PersistenceError) {
        guard !photos.isEmpty else {
            return
        }
        let findings = photos.map { photo in
            KotlinReference(
                SharedMigration.MigrationFinding(
                    code: code.rawValue,
                    entity: DatasetEntity.order.rawValue,
                    reference: photo.orderID.text,
                    detail: photo.sha256
                )
            )
        }
        do throws(SharedLedgerError) {
            let isRecorded = try await SharedLedgerError.mapCall {
                try await ledger.object.addIssues(findings: findings.map(\.object))
            }
            guard isRecorded else {
                throw .failed(diagnosticCode: "photoFindingsNotRecorded")
            }
        } catch {
            throw .saveFailed(underlying: error)
        }
    }
}
