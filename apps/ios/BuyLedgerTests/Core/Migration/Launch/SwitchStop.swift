//
//  SwitchStop.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/24.
//

import Foundation
import Testing

@testable import BuyLedger

/// 改以共用資料庫為主的途中，App 在哪一步之後終止
struct SwitchStop: CustomTestStringConvertible, Sendable {

    // MARK: - Properties

    /// 所有終止的位置
    static let all: [SwitchStop] = [
        Self(
            testDescription: "清空共用資料庫之後，匯入完成之前",
            obstruction: .sharedMeta("importCompletedAt"),
            restoresImportCount: true,
            expectedProgress: Progress(
                isImported: false,
                hasCurrencyCache: false,
                primaryStore: .swiftData,
                hasSwitchTime: false,
                unfinishedImportCount: 1
            )
        ),
        Self(
            testDescription: "確認兩邊相同之後",
            obstruction: .sharedCurrencies,
            restoresImportCount: true,
            expectedProgress: Progress(
                isImported: true,
                hasCurrencyCache: false,
                primaryStore: .swiftData,
                hasSwitchTime: false,
                unfinishedImportCount: 1
            )
        ),
        Self(
            testDescription: "複製幣別快取之後",
            obstruction: .stateDirectory,
            expectedProgress: Progress(
                isImported: true,
                hasCurrencyCache: true,
                primaryStore: .swiftData,
                hasSwitchTime: false,
                unfinishedImportCount: 1
            )
        ),
        Self(
            testDescription: "狀態檔改以共用資料庫為主之後",
            obstruction: .sharedMeta("primarySwitchedAt"),
            expectedProgress: Progress(
                isImported: true,
                hasCurrencyCache: true,
                primaryStore: .shared,
                hasSwitchTime: false,
                unfinishedImportCount: 0
            )
        ),
        Self(
            testDescription: "全部做完之後",
            obstruction: nil,
            expectedProgress: Progress(
                isImported: true,
                hasCurrencyCache: true,
                primaryStore: .shared,
                hasSwitchTime: true,
                unfinishedImportCount: 0
            )
        ),
    ]

    /// 顯示在測試結果裡的情境名稱
    let testDescription: String

    /// 讓下一步寫不進去的方式，全部做完時為 `nil`
    let obstruction: Obstruction?

    /// 終止之後是否要補回清掉的匯入次數
    var restoresImportCount = false

    /// 終止之後預期留下的進度
    let expectedProgress: Progress
}

// MARK: - Nested Types

extension SwitchStop {

    /// 讓下一步寫不進去的方式
    enum Obstruction: Equatable {

        /// 共用資料庫的一個遷移欄位寫不進去
        ///
        /// - Parameter key: 遷移欄位的名稱
        case sharedMeta(String)

        /// 共用資料庫的幣別快取寫不進去
        case sharedCurrencies

        /// 狀態檔的目錄在讀出幣別快取之後不能寫入
        case stateDirectory
    }

    /// 終止之後留在裝置上的進度，用來確認真的停在指定的位置
    struct Progress: Equatable {

        /// 共用資料庫是否匯入完成
        let isImported: Bool

        /// 共用資料庫是否有幣別快取
        let hasCurrencyCache: Bool

        /// 狀態檔記錄的主要來源
        let primaryStore: MigrationPrimaryStore?

        /// 共用資料庫是否記下切換的時間
        let hasSwitchTime: Bool

        /// 沒有結束的匯入與切換次數
        let unfinishedImportCount: Int?
    }

    /// 讀出之後讓狀態檔的目錄不能寫入的幣別快取
    private struct LockingCurrencyCache: CurrencyCacheProtocol {

        /// 實際讀寫的快取
        let cache: any CurrencyCacheProtocol

        /// 狀態檔所在的目錄
        let directory: URL

        /// 讀出快取，再讓目錄不能寫入
        ///
        /// - Returns: 快取的內容
        /// - Throws: 讀取或改變權限失敗時丟出 `.fetchFailed(underlying:)`
        func fetch() async throws(PersistenceError) -> CurrencyCacheContent {
            let content = try await cache.fetch()
            try PersistenceError.mapFetch {
                try MigrationStateStoreTestSupport.setPermissions(0o555, at: directory)
            }
            return content
        }

        /// 取代快取
        ///
        /// - Parameters:
        ///   - codes: 幣別代碼
        ///   - updatedAt: 更新的時間
        /// - Throws: 寫入失敗時丟出原本的錯誤
        func replaceAll(_ codes: [String], updatedAt: Date) async throws(PersistenceError) {
            try await cache.replaceAll(codes, updatedAt: updatedAt)
        }
    }
}

// MARK: - Internal Method

extension SwitchStop {

    /// 啟動並在這一步之後讓下一步失敗，再結束這次啟動
    ///
    /// 失敗後仍會收尾，終止時不會：清掉的次數在這裡補回，共用資料庫多出的中止紀錄不影響下次啟動
    ///
    /// - Parameter device: 以 SwiftData 為主、已經匯入過的裝置
    /// - Throws: 改變權限、讀寫任何一個資料庫失敗時丟出錯誤
    func interruptSwitch(on device: MigrationTestDevice) async throws {
        try obstruct(device)
        let operations = device.makeAssembly(at: MigrationTestDevice.switchTime).makeOperations()
        let cache = LockingCurrencyCache(
            cache: operations.launch.switching.legacyCurrencyCache,
            directory: device.locations.rootDirectory
        )
        let launch = await MigrationTestLaunch(
            obstruction == .stateDirectory
                ? operations.replacing(legacyCurrencyCache: cache)
                : operations
        )
        try await launch.terminate()
        try removeObstruction(from: device)
        if restoresImportCount {
            try MigrationStateStore(
                directory: device.locations.rootDirectory,
                writerBuild: MigrationTestDevice.appVersion
            )
            .recordImportStart()
        }
    }
}

// MARK: - Private Method

private extension SwitchStop {

    /// 讓下一步寫不進去
    ///
    /// - Parameter device: 執行的裝置
    /// - Throws: 寫入共用資料庫失敗時丟出錯誤
    func obstruct(_ device: MigrationTestDevice) throws {
        switch obstruction {
        case .sharedMeta(let key)?:
            try device.rejectSharedMeta(key)

        case .sharedCurrencies?:
            try device.rejectSharedCurrencies()

        case .stateDirectory?, nil:
            break
        }
    }

    /// 恢復成可以寫入
    ///
    /// - Parameter device: 執行的裝置
    /// - Throws: 改變權限或寫入共用資料庫失敗時丟出錯誤
    func removeObstruction(from device: MigrationTestDevice) throws {
        switch obstruction {
        case .sharedMeta(let key)?:
            try device.acceptSharedMeta(key)

        case .sharedCurrencies?:
            try device.acceptSharedCurrencies()

        case .stateDirectory?:
            try MigrationStateStoreTestSupport.setPermissions(
                0o755,
                at: device.locations.rootDirectory
            )

        case nil:
            break
        }
    }
}
