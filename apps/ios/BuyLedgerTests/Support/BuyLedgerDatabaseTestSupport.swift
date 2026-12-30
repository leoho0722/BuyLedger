//
//  BuyLedgerDatabaseTestSupport.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/9/26.
//

@testable import BuyLedger

/// 建立資料庫測試共用的 `BuyLedgerDatabase`
enum BuyLedgerDatabaseTestSupport {}

// MARK: - Internal Method

extension BuyLedgerDatabaseTestSupport {

    /// 建立使用 in-memory container 的資料庫
    ///
    /// - Returns: 沒有 store 資料夾可隔離的資料庫
    /// - Note: 容器建立經 `TestContainerCreationLock` 串行化
    static func makeInMemoryDatabase() -> BuyLedgerDatabase {
        let container = TestContainerCreationLock.withLock {
            PersistenceContainer.InMemory(context: .testing).makeContainer()
        }
        return BuyLedgerDatabase(modelContainer: container, resolveStoreDirectory: nil)
    }

    /// 以 fixture 建立磁碟資料庫
    ///
    /// - Parameter fixture: 含容器與 store 目錄的測試 fixture
    /// - Returns: 使用 fixture store 位置的資料庫
    static func makeDatabase(with fixture: ResidueProbeDiskStore) -> BuyLedgerDatabase {
        let storeDirectory = fixture.directoryURL
        return BuyLedgerDatabase(
            modelContainer: fixture.container,
            resolveStoreDirectory: { storeDirectory }
        )
    }
}
