//
//  MigrationTestDevice+Switch.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/24.
//

import Foundation
import SwiftData
import Testing

@testable import BuyLedger

// MARK: - Computed Properties

extension MigrationTestDevice {

    /// 啟動以共用資料庫為主的版本的時間，在匯入的一小時後
    static var switchTime: Date {
        launchTime.addingTimeInterval(3_600)
    }

    /// 到目前為止切換後每次比對與對齊送出的摘要
    var alignmentSummaries: [MigrationAlignmentSummary] {
        allSummaries.compactMap { summary in
            guard case .aligned(let alignmentSummary) = summary else {
                return nil
            }
            return alignmentSummary
        }
    }
}

// MARK: - Internal Method

extension MigrationTestDevice {

    /// 啟動以共用資料庫為主的版本，做完主內容出現之前的準備
    ///
    /// - Parameters:
    ///   - time: 啟動的時間
    ///   - isLegacyStoreAvailable: SwiftData 的資料庫是否正常開啟
    ///   - availableCapacity: 裝置剩下的空間
    ///   - database: 取代 SwiftData 資料庫的物件，`nil` 時使用裝置上的資料庫
    /// - Returns: 準備完成的啟動
    func launchSharedBuild(
        at time: Date = switchTime,
        isLegacyStoreAvailable: Bool = true,
        availableCapacity: Int64 = 1_000_000_000,
        database: (any BuyLedgerDatabaseProtocol)? = nil
    ) async -> MigrationTestLaunch {
        await launch(
            makeAssembly(
                at: time,
                buildPrimaryStore: .shared,
                isLegacyStoreAvailable: isLegacyStoreAvailable,
                availableCapacity: availableCapacity,
                database: database
            )
        )
    }

    /// 隔天再次啟動以共用資料庫為主的版本，這時今天還沒比對過
    ///
    /// - Parameters:
    ///   - isLegacyStoreAvailable: SwiftData 的資料庫是否正常開啟
    ///   - availableCapacity: 裝置剩下的空間
    ///   - database: 取代 SwiftData 資料庫的物件，`nil` 時使用裝置上的資料庫
    /// - Returns: 準備完成的啟動
    func launchSharedBuildNextDay(
        isLegacyStoreAvailable: Bool = true,
        availableCapacity: Int64 = 1_000_000_000,
        database: (any BuyLedgerDatabaseProtocol)? = nil
    ) async -> MigrationTestLaunch {
        await launchSharedBuild(
            at: Self.landingTime,
            isLegacyStoreAvailable: isLegacyStoreAvailable,
            availableCapacity: availableCapacity,
            database: database
        )
    }

    /// 切換後改動訂單，並在寫回 SwiftData 之前終止
    ///
    /// - Parameter change: 改動訂單的操作，都不會寫回
    /// - Throws: 改動或關閉共用資料庫失敗時丟出錯誤
    func terminateBeforeWriteBack(
        _ change: (OrderService) async throws -> Void
    ) async throws {
        let launch = await launchSharedBuild()
        // 停在快照時，之後的寫入都不會寫回
        _ = await launch.operations.coordinator.takeSnapshot {}
        try await change(launch.makeOrderService(for: makeDatabase()))
        try await launch.terminate()
    }

    /// 直接換掉 SwiftData 一筆訂單的照片，不改變共用資料庫
    ///
    /// - Parameters:
    ///   - orderID: 訂單編號
    ///   - photos: 新的照片
    /// - Throws: 找不到訂單，或讀取、儲存失敗時丟出錯誤
    func replaceLegacyPhotos(ofOrder orderID: String, with photos: [Data]) throws {
        let context = ModelContext(container)
        let records = try context.fetch(FetchDescriptor<OrderRecord>())
        try #require(records.first { $0.id == orderID }).photos = photos
        try context.save()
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
