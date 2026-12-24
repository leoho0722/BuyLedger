//
//  MigrationOperations+TestSupport.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/24.
//

import Foundation

@testable import BuyLedger

extension MigrationOperations {

    /// 換掉讀取探針或目前時間，其他元件維持相同
    ///
    /// - Parameters:
    ///   - readProbes: 新的讀取探針，沒有指定時維持原本的
    ///   - now: 取得目前時間的方式，沒有指定時維持原本的
    /// - Returns: 換掉之後的操作
    func replacing(
        readProbes: [LedgerReadProbe]? = nil,
        now: (@Sendable () -> Date)? = nil
    ) -> Self {
        Self(
            isLegacyStoreAvailable: isLegacyStoreAvailable,
            stateStore: stateStore,
            ledger: ledger,
            coordinator: coordinator,
            importer: importer,
            comparison: LedgerComparison(
                coordinator: coordinator,
                legacyReader: comparison.legacyReader,
                sharedReader: comparison.sharedReader,
                readProbes: readProbes ?? comparison.readProbes
            ),
            reporter: reporter,
            locations: locations,
            calendar: calendar,
            now: now ?? self.now
        )
    }
}
