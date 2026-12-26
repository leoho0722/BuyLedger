//
//  LaunchPersistence.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/24.
//

import Foundation
import SwiftData

/// App 啟動時開啟的 SwiftData 資料庫；每個行程只建立一次，由 App 進入點交給使用它的物件
struct LaunchPersistence: Sendable {

    // MARK: - Properties

    /// 開啟的容器；狀態是 `degraded` 時是空的記憶體資料庫
    let container: ModelContainer

    /// 資料庫開不開得起來，決定能不能顯示一般介面
    let status: PersistenceContainer.Status

    /// 匯入時讀取的資料庫，沒有正常開啟或找不到檔案時為 `nil`
    let legacyStore: LegacyStoreSource?

    /// 讀寫 ``container`` 的資料庫；每次啟動只有一個，交易才會依序執行
    let database: any BuyLedgerDatabaseProtocol
}

// MARK: - Init

extension LaunchPersistence {

    /// 使用正式資料庫的開啟結果，復原時從 Application Support 目錄搬移檔案
    ///
    /// - Parameter bootstrap: 開啟的結果
    init(bootstrap: PersistenceContainer.Bootstrap) {
        self.init(
            bootstrap: bootstrap,
            database: BuyLedgerDatabase(
                modelContainer: bootstrap.container,
                storeLocation: .applicationSupport {
                    try FileManager.default.url(
                        for: .applicationSupportDirectory,
                        in: .userDomainMask,
                        appropriateFor: nil,
                        create: true
                    )
                }
            )
        )
    }

    /// 使用正式資料庫的開啟結果與指定的資料庫，Preview 以這個方式改用範例資料
    ///
    /// - Parameters:
    ///   - bootstrap: 開啟的結果
    ///   - database: 讀寫資料的資料庫
    init(bootstrap: PersistenceContainer.Bootstrap, database: any BuyLedgerDatabaseProtocol) {
        let storeURL = Self.storeURL(of: bootstrap.container)
        self.init(
            container: bootstrap.container,
            status: bootstrap.status,
            legacyStore: bootstrap.status == .healthy ? storeURL.map { .file($0) } : nil,
            database: database
        )
    }

#if DEBUG
    /// 使用 UI 測試準備好的資料庫，一律視為正常
    ///
    /// - Parameters:
    ///   - uiTestContainer: 已經放好測試資料的容器
    ///   - storeLocation: 復原時要處理的位置
    init(uiTestContainer: ModelContainer, storeLocation: BuyLedgerDatabase.StoreLocation) {
        self.init(
            container: uiTestContainer,
            status: .healthy,
            legacyStore: Self.storeURL(of: uiTestContainer).map { .file($0) } ?? .inMemory,
            database: BuyLedgerDatabase(
                modelContainer: uiTestContainer,
                storeLocation: storeLocation
            )
        )
    }
#endif
}

// MARK: - Private Method

private extension LaunchPersistence {

    /// 取得資料庫檔案的位置
    ///
    /// - Parameter container: SwiftData 的容器
    /// - Returns: 資料庫檔案，資料只在記憶體時為 `nil`
    static func storeURL(of container: ModelContainer) -> URL? {
        container.configurations.first { !$0.isStoredInMemoryOnly }?.url
    }
}
