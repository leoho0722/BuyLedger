//
//  SharedLedgerStatus.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/24.
//

import BuyLedgerSharedData
import BuyLedgerSharedMigration

/// 共用資料庫記錄的遷移狀態
struct SharedLedgerStatus: Equatable, Sendable {

    // MARK: - Properties

    /// 匯入完成的時間，沒有完成時為 `nil`
    let importCompletedAt: EpochMilliseconds?

    /// 最近一次匯入的結果，沒有匯入過或讀不懂時為 `nil`
    let lastImportOutcome: LegacyImportOutcome?

    /// 匯入連續失敗的次數
    let consecutiveImportFailures: Int

    /// 改用共用資料庫為主的時間，沒有切換過時為 `nil`
    let switchedAt: EpochMilliseconds?

    /// 改回以 SwiftData 為主的時間，沒有改回過時為 `nil`
    let landedAt: EpochMilliseconds?

    /// 目前每一種紀錄的筆數
    let recordCounts: [DatasetEntity: Int]

    /// 記錄過的問題，依記錄的順序
    let issues: [MigrationIssue]

    /// 匯入完成當時每一種紀錄的筆數，那時兩邊相同；沒有匯入完成過或讀不懂時為 `nil`
    var importedRecordCounts: [DatasetEntity: Int]?

    /// 比對發現資料不同，還沒有清空重建
    var isRebuildPending = false

    /// SwiftData 退役的紀錄，沒有或讀不懂時為 `nil`
    var retirement: LegacyStoreRetirement?

    /// 最近一次確定兩邊相同的時間，包含匯入完成；從來沒有相同過時為 `nil`
    var lastMatchedAt: EpochMilliseconds?

    /// 之前的版本沒有完成的寫回，沒有時為 `nil`
    var unfinishedLanding: UnfinishedLanding?

    /// 新安裝確認沒有 SwiftData 資料庫的時間，沒有記過時為 `nil`
    var legacyStoreAbsentAt: EpochMilliseconds?

    /// 使用者選擇以空白帳本開始的時間，沒有選過時為 `nil`
    var startedEmptyAt: EpochMilliseconds?
}

// MARK: - Nested Types

extension SharedLedgerStatus {

    /// 之前的版本把共用資料庫的資料寫回 SwiftData，還沒做完就停下；SwiftData 可能已經改寫了一部分
    struct UnfinishedLanding: Equatable, Sendable {

        /// 寫回之前的冷備份目錄名，沒有紀錄時為 `nil`
        let backupName: String?
    }
}

// MARK: - Init

extension SharedLedgerStatus {

    /// 由共用模組的狀態轉換；寫在 extension 才能保留合成的 memberwise init
    ///
    /// - Parameter status: 共用模組讀出的狀態
    init(_ status: SharedMigration.MigrationLedgerStatus) {
        self.init(
            importCompletedAt: status.importCompletedAtEpochMillis.map { EpochMilliseconds($0) },
            lastImportOutcome: status.importLastOutcome.map { LegacyImportOutcome($0) },
            consecutiveImportFailures: Int(status.importConsecutiveFailures),
            switchedAt: status.primarySwitchedAtEpochMillis.map { EpochMilliseconds($0) },
            landedAt: status.landedAtEpochMillis.map { EpochMilliseconds($0) },
            recordCounts: Self.makeCounts(status.recordCounts),
            issues: status.issues.map { issue in
                MigrationIssue(
                    code: issue.code,
                    entity: issue.entity,
                    reference: issue.reference,
                    detail: issue.detail
                )
            },
            importedRecordCounts: status.importedRecordCounts.map { Self.makeCounts($0) },
            isRebuildPending: status.isRebuildPending,
            retirement: status.retirement.map { LegacyStoreRetirement($0) },
            lastMatchedAt: status.lastMatchedAtEpochMillis.map { EpochMilliseconds($0) },
            unfinishedLanding: status.unfinishedLanding.map { landing in
                UnfinishedLanding(backupName: landing.backupName)
            },
            legacyStoreAbsentAt: status.legacyStoreAbsentAtEpochMillis
                .map { EpochMilliseconds($0) },
            startedEmptyAt: status.startedEmptyAtEpochMillis.map { EpochMilliseconds($0) }
        )
    }
}

// MARK: - Computed Properties

extension SharedLedgerStatus {

    /// 訂單的筆數
    var orderCount: Int {
        recordCounts[.order] ?? 0
    }

    /// 沒有任何一種紀錄
    var isEmpty: Bool {
        recordCounts.values.allSatisfy { $0 == 0 }
    }

    /// 帳本已經填入資料；三種完成標記都沒有時，不能當成使用者的帳本
    var isFilled: Bool {
        importCompletedAt != nil || legacyStoreAbsentAt != nil || startedEmptyAt != nil
    }

    /// 新安裝就以空的帳本開始，從來沒有匯入過 SwiftData
    var isLegacyStoreAbsent: Bool {
        legacyStoreAbsentAt != nil && importCompletedAt == nil
    }

    /// 紀錄能確定共用資料庫是主要來源，或 SwiftData 已經退役；狀態檔讀不到時只用它就能重建
    var canRebuildState: Bool {
        SharedLedgerAccess.readable(self).markers.indicatesSharedPrimary
            || retirement?.isValid(landedAt: landedAt) == true
    }

    /// 匯入已經完成，也沒有等待重建
    var isImported: Bool {
        importCompletedAt != nil && !isRebuildPending
    }

    /// 匯入連續失敗是否已經達到上限，之後不再自動嘗試
    var hasReachedImportFailureLimit: Bool {
        let maximumConsecutiveFailures = 3
        return consecutiveImportFailures >= maximumConsecutiveFailures
    }
}

// MARK: - Private Method

private extension SharedLedgerStatus {

    /// 把共用模組的筆數改成以紀錄種類為鍵
    ///
    /// - Parameter counts: 共用模組讀出的筆數
    /// - Returns: 每一種紀錄的筆數
    static func makeCounts(_ counts: SharedData.LedgerRecordCounts) -> [DatasetEntity: Int] {
        [
            .category: Int(counts.categories),
            .paymentMethod: Int(counts.paymentMethods),
            .orderSource: Int(counts.orderSources),
            .reconciliationStatus: Int(counts.reconciliationStatuses),
            .feeItem: Int(counts.feeItems),
            .campaign: Int(counts.campaigns),
            .campaignReminderLink: Int(counts.reminderLinks),
            .order: Int(counts.orders),
        ]
    }
}
