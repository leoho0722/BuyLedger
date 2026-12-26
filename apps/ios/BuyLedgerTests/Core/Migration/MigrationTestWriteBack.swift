//
//  MigrationTestWriteBack.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerShared
import BuyLedgerSharedData
import Synchronization
import Testing

@testable import BuyLedger

/// 讓一次啟動的寫入在指定的 SwiftData 資料庫重做，途中可以換成會失敗的資料庫
///
/// 第一次用到才接上掛勾，之前直接改動共用資料庫不會寫回，用來做出兩邊的差異
final class MigrationTestWriteBack: Sendable {

    // MARK: - Properties

    /// 目前寫回的資料庫，還沒接上掛勾時為 `nil`
    private let database = Mutex<(any BuyLedgerDatabaseProtocol)?>(nil)
}

// MARK: - Internal Method

extension MigrationTestWriteBack {

    /// 之後的寫入改在這個資料庫重做，還沒接上掛勾時先接上
    ///
    /// - Parameters:
    ///   - database: 要寫回的資料庫
    ///   - operations: 這次啟動的遷移操作
    func use(_ database: any BuyLedgerDatabaseProtocol, for operations: MigrationOperations) {
        let isAttached = self.database.withLock { current in
            defer { current = database }
            return current != nil
        }
        guard !isAttached else {
            return
        }

        let ledger = operations.ledger
        let hook = LedgerWriteBackHook(
            coordinator: operations.coordinator,
            replay: { [self] operation in
                guard let database = self.database.withLock({ $0 }) else {
                    return .unknown
                }
                return await LedgerWriteBack(database: database).replay(operation.object)
            },
            recordWrite: { operationName, outcome in
                await ledger.recordWrite(operationName, outcome)
            }
        )
        #expect(ledger.environment.object.ledgerWriter().attachWriteBack(writeBack: hook))
    }
}
