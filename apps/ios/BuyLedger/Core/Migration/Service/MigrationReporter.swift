//
//  MigrationReporter.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/24.
//

import OSLog

/// 讀出遷移狀態頁要顯示的內容
struct MigrationReporter: Sendable {

    // MARK: - Properties

    /// SwiftData 的資料庫是否正常開啟；沒有時讀到的是空的替代資料庫，不可以計算筆數
    let isLegacyStoreAvailable: Bool

    /// 計算 SwiftData 的筆數
    let legacyReader: LegacyLedgerReader

    /// 開啟共用資料庫的方式
    let preparer: LedgerPreparer
}

// MARK: - Internal Method

extension MigrationReporter {

    /// 讀出兩個資料庫的筆數與遷移紀錄，不會建立共用資料庫
    ///
    /// - Returns: 狀態頁顯示的內容
    func makeReport() async -> MigrationReport {
        MigrationReport(
            legacyRecordCounts: await legacyRecordCounts(),
            ledger: await preparer.currentAccess()
        )
    }
}

// MARK: - Private Method

private extension MigrationReporter {

    /// 計算 SwiftData 每一種紀錄的筆數，不讀出內容
    ///
    /// - Returns: 每一種紀錄的筆數，資料庫沒有開啟或讀取失敗時為 `nil`
    func legacyRecordCounts() async -> [DatasetEntity: Int]? {
        guard isLegacyStoreAvailable else {
            return nil
        }
        do {
            return try await legacyReader.countRecords()
        } catch {
            AppLogger.persistence.error("讀不到 SwiftData 的筆數：\(String(describing: error))")
            return nil
        }
    }
}
