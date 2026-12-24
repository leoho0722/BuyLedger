//
//  MigrationTestDevice+Switch.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/24.
//

import Foundation

@testable import BuyLedger

// MARK: - Computed Properties

extension MigrationTestDevice {

    /// 啟動以共用資料庫為主的版本的時間，在匯入的一小時後
    static var switchTime: Date {
        launchTime.addingTimeInterval(3_600)
    }
}

// MARK: - Internal Method

extension MigrationTestDevice {

    /// 啟動以共用資料庫為主的版本，做完主內容出現之前的準備
    ///
    /// - Parameters:
    ///   - time: 啟動的時間
    ///   - availableCapacity: 裝置剩下的空間
    ///   - database: 取代 SwiftData 資料庫的物件，`nil` 時使用裝置上的資料庫
    /// - Returns: 準備完成的啟動
    func launchSharedBuild(
        at time: Date = switchTime,
        availableCapacity: Int64 = 1_000_000_000,
        database: (any BuyLedgerDatabaseProtocol)? = nil
    ) async -> MigrationTestLaunch {
        await launch(
            makeAssembly(
                at: time,
                buildPrimaryStore: .shared,
                availableCapacity: availableCapacity,
                database: database
            )
        )
    }

    /// 只改動共用資料庫的訂單，兩邊的資料變成不同
    ///
    /// - Throws: 開啟資料庫或寫入失敗時丟出錯誤
    func changeSharedOrders() throws {
        try executeOnSharedDatabase("UPDATE LedgerOrder SET notes = 'changed'")
    }

    /// 讓共用資料庫的訂單在每次匯入完成之後都被改動，重建也不會相同
    ///
    /// - Throws: 開啟資料庫或寫入失敗時丟出錯誤
    func changeSharedOrdersAfterEachImport() throws {
        try changeSharedOrders()
        try executeOnSharedDatabase(
            """
            CREATE TRIGGER changeOrders AFTER INSERT ON MigrationMeta
            WHEN NEW.key = 'importCompletedAt'
            BEGIN UPDATE LedgerOrder SET notes = 'changed'; END
            """
        )
    }

    /// 讓共用資料庫寫不進幣別快取，其他寫入照常
    ///
    /// - Throws: 開啟資料庫或寫入失敗時丟出錯誤
    func rejectSharedCurrencies() throws {
        try executeOnSharedDatabase(
            """
            CREATE TRIGGER rejectCurrencies BEFORE INSERT ON CurrencyMetadata
            BEGIN SELECT RAISE(ABORT, 'rejected'); END
            """
        )
    }

    /// 讓之前寫不進去的幣別快取恢復正常
    ///
    /// - Throws: 開啟資料庫或寫入失敗時丟出錯誤
    func acceptSharedCurrencies() throws {
        try executeOnSharedDatabase("DROP TRIGGER rejectCurrencies")
    }

    /// 讀出共用資料庫的幣別快取
    ///
    /// - Returns: 依字母順序排列的幣別代碼
    /// - Throws: 開啟資料庫或讀取失敗時丟出錯誤
    func sharedCurrencyCodes() throws -> [String] {
        try SQLiteTestDatabase.firstColumnValues(
            of: "SELECT code FROM CurrencyMetadata ORDER BY code",
            at: sharedDatabaseURL
        )
    }
}
