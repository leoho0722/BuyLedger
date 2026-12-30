//
//  SharedTestLedger.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/30.
//

import BuyLedgerShared
import BuyLedgerSharedMigration
import Foundation
import SQLite3

@testable import BuyLedger

/// 測試期間存在的空共用資料庫
struct SharedTestLedger {

    // MARK: - Properties

    /// 固定的現在時間
    var clockEpochMillis: Int64 = 1_700_000_000_000

    /// 固定時區的 IANA 名稱
    var timeZoneID = "Asia/Taipei"

    /// 固定的每週第一天，1 是週日
    var firstWeekday: Int32 = 1

    /// 寫不進新資料的資料表，可以加上 SQL 條件，用來模擬寫入失敗；`nil` 時全部可以寫入
    var rejectedInsertTarget: String?
}

// MARK: - Internal Method

extension SharedTestLedger {

    /// 建立空的共用資料庫後執行測試，結束時關閉並刪除
    ///
    /// - Parameter body: 使用共用物件的測試
    /// - Throws: 建立資料庫、`body` 或刪除目錄失敗時丟出錯誤
    func withEnvironment(
        _ body: (KotlinReference<SharedEnvironment>) async throws -> Void
    ) async throws {
        let directory = try TemporaryLedgerDirectory()
        let environment = KotlinReference(
            SharedLedgerTestSupport.makeEnvironment(
                in: directory,
                clockEpochMillis: clockEpochMillis,
                timeZoneID: timeZoneID,
                firstWeekday: firstWeekday
            )
        )
        // 開始匯入會建立空的資料庫，放棄後資料庫仍然開啟
        _ = try await environment.object.makeLegacyImportSession().begin()
        if let rejectedInsertTarget {
            _ = try SQLiteTestDatabase(
                url: directory.locations.sharedDatabaseDirectory
                    .appending(path: "BuyLedger-shared.db")
            ).firstColumnValues(
                of: """
                    CREATE TRIGGER rejectInserts BEFORE INSERT ON \(rejectedInsertTarget)
                    BEGIN SELECT RAISE(ABORT, 'rejected'); END
                    """,
                flags: SQLITE_OPEN_READWRITE
            )
        }
        try await body(environment)
        try await environment.object.close()
        try directory.remove()
    }
}
