//
//  LegacyStoreImporter.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/24.
//

import Foundation
import OSLog

/// 確認空間、寫好冷備份之後，把 SwiftData 匯入共用資料庫
struct LegacyStoreImporter: Sendable {

    // MARK: - Properties

    /// SwiftData 的資料庫檔案；測試把資料只放在記憶體時為 `nil`，不檢查空間也不備份
    let storeFile: LegacyStoreFile?

    /// 讀出 SwiftData 並交給共用模組的方式
    let exporter: LegacyLedgerExporter

    /// 開啟共用資料庫的方式
    let preparer: LedgerPreparer

    /// 取得目前時間，用來計算匯入花的時間
    let now: @Sendable () -> Date

    /// 記錄一件工作的摘要
    let recordSummary: @Sendable (MigrationSummary) -> Void
}

// MARK: - Nested Types

extension LegacyStoreImporter {

    /// 嘗試匯入的結果
    enum Attempt: Equatable, Sendable {

        /// 前提不成立，沒有開始匯入
        ///
        /// - Parameter reason: 沒有開始的原因
        case notStarted(MigrationAttentionReason)

        /// 匯入已經結束
        ///
        /// - Parameter outcome: 匯入的結果
        case ended(LegacyImportOutcome)

        // MARK: - Computed Properties

        /// 重試也不會改變的原因；已經完成，或開始之後才失敗時為 `nil`
        var stopReason: MigrationAttentionReason? {
            switch self {
            case .notStarted(let reason):
                reason

            case .ended(.ledgerUnavailable):
                .sharedDatabaseUnreadable

            case .ended(.clearRefused):
                .sharedStoreIsPrimary

            case .ended:
                nil
            }
        }
    }
}

// MARK: - Internal Method

extension LegacyStoreImporter {

    /// 刪掉寫到一半就中斷的冷備份，刪不掉時留到下次啟動
    func removeUnfinishedBackups() {
        do {
            try storeFile?.backup.removeUnfinishedBackups()
        } catch {
            AppLogger.persistence.error("沒有刪掉寫到一半的冷備份：\(String(describing: error))")
        }
    }

    /// 匯入一次；清空後找不回共用資料庫的訂單、空間不足、沒有原始備份或要先保留共用資料庫時不開始
    ///
    /// - Parameter allowsEmptyLegacyStore: 使用者是否已經同意維持沒有訂單，這時不檢查共用資料庫有沒有訂單
    /// - Returns: 匯入的結果
    func run(allowsEmptyLegacyStore: Bool = false) async -> Attempt {
        if let reason = await legacyStoreBlockingReason(allowsEmpty: allowsEmptyLegacyStore)
            ?? storeFileBlockingReason() {
            return .notStarted(reason)
        }
        // 確定 SwiftData 有訂單之後才移開：先移開，下次啟動就不會讓使用者選擇還原
        if !allowsEmptyLegacyStore, let reason = await preparer.deferRebuildIfLedgerIsKept() {
            return .notStarted(reason)
        }

        let startTime = now()
        let result = await exporter.run(with: preparer.ledger.makeImportSession())
        recordSummary(
            .imported(
                MigrationImportSummary(
                    result: result,
                    duration: now().timeIntervalSince(startTime),
                    appVersion: exporter.appVersion
                )
            )
        )
        return .ended(result.outcome)
    }
}

// MARK: - Private Method

private extension LegacyStoreImporter {

    /// 確認清空共用資料庫之後，訂單可以從 SwiftData 重新匯入
    ///
    /// - Parameter allowsEmpty: SwiftData 沒有訂單時是否直接開始
    /// - Returns: 不能開始匯入的原因，可以開始時為 `nil`
    func legacyStoreBlockingReason(allowsEmpty: Bool) async -> MigrationAttentionReason? {
        let legacyOrderCount: Int?
        do {
            legacyOrderCount = try await LegacyLedgerReader(database: exporter.database)
                .countRecords()[.order]
        } catch {
            AppLogger.persistence.error("讀不到 SwiftData 的筆數：\(String(describing: error))")
            return .legacyStoreUnavailable
        }
        guard legacyOrderCount == 0, !allowsEmpty else {
            return nil
        }

        switch await preparer.currentAccess() {
        case .missing:
            return nil

        case .readable(let status):
            return status.recordCounts[.order] == 0 ? nil : .legacyStoreEmpty

        case .notOpened, .newerSchema, .unopenable, .unreadable:
            return .sharedDatabaseUnreadable
        }
    }

    /// 檢查空間並備妥原始備份
    ///
    /// - Returns: 不能開始匯入的原因，可以開始時為 `nil`
    func storeFileBlockingReason() -> MigrationAttentionReason? {
        guard let storeFile else {
#if DEBUG
            AppLogger.persistence.info("SwiftData 只在記憶體，略過冷備份")
            return nil
#else
            // 正式版的資料一定在檔案裡，沒有檔案可以備份時不匯入
            return .backupFailed
#endif
        }
        guard storeFile.hasSpace(for: storeFile.requiredByteCountForImport) else {
            return .insufficientSpace
        }

        do {
            _ = try storeFile.backup.prepareOriginal()
            return nil
        } catch {
            AppLogger.persistence.error("冷備份失敗：\(String(describing: error))")
            return .backupFailed
        }
    }
}
