//
//  SharedTestLedger.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/30.
//

import BuyLedgerShared
import BuyLedgerSharedData
import Foundation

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

// MARK: - Nested Types

extension SharedTestLedger {

    /// 準備帳本時的錯誤
    enum PreparationError: Error {

        /// 沒有建立可以使用的帳本
        case notUsable
    }
}

// MARK: - Internal Method

extension SharedTestLedger {

    /// 在還沒有帳本的共用物件建立空的資料庫，建立之後保持開啟
    ///
    /// - Parameter environment: 還沒有帳本的共用物件
    /// - Throws: 沒有建立可以使用的帳本時丟出 `PreparationError.notUsable`
    func createLedger(in environment: KotlinReference<SharedEnvironment>) async throws {
        let result = try await environment.object.launchLedger().create()
        guard result is SharedData.LaunchLedgerResult.Usable else {
            throw PreparationError.notUsable
        }
    }

    /// 建立空的共用資料庫後執行測試，結束時關閉並刪除
    ///
    /// - Parameter body: 使用共用物件的測試
    /// - Throws: 建立資料庫、`body` 或刪除目錄失敗時丟出錯誤
    func withEnvironment(
        _ body: (KotlinReference<SharedEnvironment>) async throws -> Void
    ) async throws {
        let directory = try TemporaryLedgerDirectory()
        let environment = KotlinReference(
            SharedLedgerTestSupport().makeEnvironment(
                in: directory,
                clockEpochMillis: clockEpochMillis,
                timeZoneID: timeZoneID,
                firstWeekday: firstWeekday
            )
        )
        try await createLedger(in: environment)
        if let rejectedInsertTarget {
            try SQLiteTestDatabase(
                url: directory.locations.sharedDatabaseDirectory
                    .appending(path: "BuyLedger-shared.db")
            ).execute(
                """
                CREATE TRIGGER rejectInserts BEFORE INSERT ON \(rejectedInsertTarget)
                BEGIN SELECT RAISE(ABORT, 'rejected'); END
                """
            )
        }
        try await body(environment)
        try await environment.object.close()
        try directory.remove()
    }
}
