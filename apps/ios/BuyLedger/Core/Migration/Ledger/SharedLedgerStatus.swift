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

    /// 資料寫回 SwiftData 的時間，沒有寫回過時為 `nil`
    let landedAt: EpochMilliseconds?

    /// 每一種紀錄的筆數
    let recordCounts: [DatasetEntity: Int]

    /// 記錄過的問題，依記錄的順序
    let issues: [MigrationIssue]

    /// 比對發現資料不同，還沒有清空重建
    var isRebuildPending = false

    /// 影子期的統計
    var shadow = ShadowStatistics()

    /// 公式對照的統計
    var formula = FormulaCheckStatistics()

    /// 還沒完成的落地
    var landing = Landing()

    /// 最近一次寫回 SwiftData 的結果，沒有寫回過或讀不懂時為 `nil`
    var lastAlignment: Alignment?

    /// 切換後還沒完成的對齊使用的冷備份目錄名，沒有時為 `nil`
    var alignmentBackupName: String?

    /// 兩邊都沒有照片檔的訂單編號
    var orderIDsMissingPhotos: [String] = []
}

// MARK: - Nested Types

extension SharedLedgerStatus {

    /// 還沒完成的落地 (把共用資料庫的資料寫回 SwiftData)
    struct Landing: Equatable, Sendable {

        /// 開始過幾次，完成後歸零
        var attemptCount = 0

        /// 冷備份的目錄名，還沒開始時為 `nil`
        var backupName: String?

        /// 上一次沒有完成的原因；執行到一半就終止、還沒開始或讀不懂時為 `nil`
        var failure: LandingFailure?

        // MARK: - Computed Properties

        /// 開始過卻沒有完成，SwiftData 可能已經改寫了一部分
        var isUnfinished: Bool {
            self != Self()
        }
    }

    /// 一次把共用資料庫的資料寫回 SwiftData 的結果
    struct Alignment: Equatable, Sendable {

        /// 寫回並確認兩邊相同的時間
        let completedAt: EpochMilliseconds

        /// 改動 SwiftData 的筆數
        let counts: ReverseAlignment.Counts

        /// 寫回之前的冷備份目錄名
        let backupName: String
    }
}

// MARK: - Init

extension SharedLedgerStatus {

    /// 由共用模組的狀態轉換；寫在 extension 才能保留合成的 memberwise init
    ///
    /// - Parameter status: 共用模組讀出的狀態
    init(_ status: SharedMigration.MigrationLedgerStatus) {
        let counts = status.recordCounts
        self.init(
            importCompletedAt: status.importCompletedAtEpochMillis.map { EpochMilliseconds($0) },
            lastImportOutcome: status.importLastOutcome.map { LegacyImportOutcome($0) },
            consecutiveImportFailures: Int(status.importConsecutiveFailures),
            switchedAt: status.primarySwitchedAtEpochMillis.map { EpochMilliseconds($0) },
            landedAt: status.landedAtEpochMillis.map { EpochMilliseconds($0) },
            recordCounts: [
                .category: Int(counts.categories),
                .paymentMethod: Int(counts.paymentMethods),
                .orderSource: Int(counts.orderSources),
                .reconciliationStatus: Int(counts.reconciliationStatuses),
                .feeItem: Int(counts.feeItems),
                .campaign: Int(counts.campaigns),
                .campaignReminderLink: Int(counts.reminderLinks),
                .order: Int(counts.orders),
            ],
            issues: status.issues.map { issue in
                MigrationIssue(
                    code: issue.code,
                    entity: issue.entity,
                    reference: issue.reference,
                    detail: issue.detail
                )
            },
            isRebuildPending: status.isRebuildPending,
            shadow: ShadowStatistics(status.shadow),
            formula: FormulaCheckStatistics(status.formula),
            landing: Landing(
                attemptCount: Int(status.landing.attemptCount),
                backupName: status.landing.backupName,
                failure: status.landing.stop.flatMap { LandingFailure($0) }
            ),
            lastAlignment: status.lastAlignment.map { alignment in
                Alignment(
                    completedAt: EpochMilliseconds(alignment.completedAtEpochMillis),
                    counts: ReverseAlignment.Counts(
                        insertedCount: Int(alignment.insertedCount),
                        updatedCount: Int(alignment.updatedCount),
                        removedCount: Int(alignment.removedCount)
                    ),
                    backupName: alignment.backupName
                )
            },
            alignmentBackupName: status.alignmentBackupName,
            orderIDsMissingPhotos: status.orderIdsMissingPhotos
        )
    }
}

// MARK: - Computed Properties

extension SharedLedgerStatus {

    /// 訂單的筆數
    var orderCount: Int {
        recordCounts[.order] ?? 0
    }

    /// 匯入已經完成，也沒有等待重建
    var isImported: Bool {
        importCompletedAt != nil && !isRebuildPending
    }
}
