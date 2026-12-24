//
//  LaunchPersistence.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/24.
//

import Dependencies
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
}

// MARK: - Init

extension LaunchPersistence {

    /// 使用正式資料庫的開啟結果
    ///
    /// - Parameter bootstrap: 開啟的結果
    init(bootstrap: PersistenceContainer.Bootstrap) {
        let storeURL = Self.storeURL(of: bootstrap.container)
        self.init(
            container: bootstrap.container,
            status: bootstrap.status,
            legacyStore: bootstrap.status == .healthy ? storeURL.map { .file($0) } : nil
        )
    }

#if DEBUG
    /// 使用 UI 測試準備好的資料庫，一律視為正常
    ///
    /// - Parameter uiTestContainer: 已經放好測試資料的容器
    init(uiTestContainer: ModelContainer) {
        self.init(
            container: uiTestContainer,
            status: .healthy,
            legacyStore: Self.storeURL(of: uiTestContainer).map { .file($0) } ?? .inMemory
        )
    }
#endif
}

// MARK: - Internal Method

extension LaunchPersistence {

    /// 建立正式的資料庫，復原時從 Application Support 目錄搬移檔案
    ///
    /// - Returns: 使用 ``container`` 的資料庫；每次啟動只建立一個，交易才會依序執行
    func makeDatabase() -> BuyLedgerDatabase {
        BuyLedgerDatabase(
            modelContainer: container,
            storeLocation: .applicationSupport {
                try FileManager.default.url(
                    for: .applicationSupportDirectory,
                    in: .userDomainMask,
                    appropriateFor: nil,
                    create: true
                )
            }
        )
    }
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

// MARK: - DependencyKey

/// 把 SwiftData 資料庫的開啟結果註冊進 TCA 依賴系統，讓 App 進入點之外的啟動設定也能讀取
enum PersistenceStatusKey: DependencyKey {

    /// 開啟結果由 App 進入點注入，沒有注入代表啟動順序有誤，直接中止
    static var liveValue: PersistenceContainer.Status {
        fatalError("The persistence status must be injected by AppLaunchConfigurator.")
    }
}

// MARK: - DependencyValues

extension DependencyValues {

    /// SwiftData 資料庫開不開得起來
    var persistenceStatus: PersistenceContainer.Status {
        get { self[PersistenceStatusKey.self] }
        set { self[PersistenceStatusKey.self] = newValue }
    }
}
