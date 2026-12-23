//
//  MigrationReporter.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/24.
//

import OSLog
import SwiftData

/// 讀出遷移狀態頁要顯示的內容
struct MigrationReporter: Sendable {

    // MARK: - Properties

    /// SwiftData 的資料庫
    let database: any BuyLedgerDatabaseProtocol

    /// 共用資料庫
    let ledger: SharedLedger
}

// MARK: - Internal Method

extension MigrationReporter {

    /// 讀出兩個資料庫的筆數與遷移紀錄，不會建立共用資料庫
    ///
    /// - Returns: 狀態頁顯示的內容
    func makeReport() async -> MigrationReport {
        MigrationReport(
            legacyRecordCounts: await legacyRecordCounts(),
            ledger: await ledger.readAccess()
        )
    }
}

// MARK: - Private Method

private extension MigrationReporter {

    /// 計算 SwiftData 每一種紀錄的筆數，不讀出內容
    ///
    /// - Returns: 每一種紀錄的筆數，讀取失敗時為 `nil`
    func legacyRecordCounts() async -> [DatasetEntity: Int]? {
        do {
            return try await database.read { context throws(PersistenceError) in
                try PersistenceError.mapFetch {
                    [
                        .category: try context.fetchCount(FetchDescriptor<CategoryRecord>()),
                        .paymentMethod: try context.fetchCount(
                            FetchDescriptor<PaymentMethodRecord>()
                        ),
                        .orderSource: try context.fetchCount(FetchDescriptor<OrderSourceRecord>()),
                        .reconciliationStatus: try context.fetchCount(
                            FetchDescriptor<ReconciliationStatusRecord>()
                        ),
                        .feeItem: try context.fetchCount(FetchDescriptor<FeeItemRecord>()),
                        .campaign: try context.fetchCount(FetchDescriptor<CampaignRecord>()),
                        .campaignReminderLink: try context.fetchCount(
                            FetchDescriptor<CampaignReminderRecord>()
                        ),
                        .order: try context.fetchCount(FetchDescriptor<OrderRecord>()),
                    ]
                }
            }
        } catch {
            AppLogger.persistence.error("讀不到 SwiftData 的筆數：\(String(describing: error))")
            return nil
        }
    }
}
