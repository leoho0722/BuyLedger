//
//  MigrationOperations+TestSupport.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/24.
//

@testable import BuyLedger

extension MigrationOperations {

    /// 換掉部分元件，其他元件維持相同
    ///
    /// - Parameters:
    ///   - readProbes: 新的讀取探針，沒有指定時維持原本的
    ///   - legacyCurrencyCache: 切換時複製的幣別快取，沒有指定時維持原本的
    /// - Returns: 換掉之後的操作
    func replacing(
        readProbes: [LedgerReadProbe]? = nil,
        legacyCurrencyCache: (any CurrencyCacheProtocol)? = nil
    ) -> Self {
        let comparison = LedgerComparison(
            legacyReader: launch.switching.comparison.legacyReader,
            sharedReader: launch.switching.comparison.sharedReader,
            readProbes: readProbes ?? launch.switching.comparison.readProbes
        )
        return Self(
            stateStore: stateStore,
            ledger: ledger,
            preparer: preparer,
            launch: launch.replacing(
                comparison: comparison,
                legacyCurrencyCache: legacyCurrencyCache
                    ?? launch.switching.legacyCurrencyCache
            ),
            importer: importer,
            backupRetention: backupRetention,
            reporter: reporter
        )
    }
}

extension LaunchPreparation {

    /// 換掉切換使用的部分元件，其他元件維持相同
    ///
    /// - Parameters:
    ///   - comparison: 比對兩個資料庫的方式
    ///   - legacyCurrencyCache: 切換時複製的幣別快取
    /// - Returns: 換掉之後的準備
    func replacing(
        comparison: LedgerComparison,
        legacyCurrencyCache: any CurrencyCacheProtocol
    ) -> Self {
        Self(
            legacyStore: legacyStore,
            stateStore: stateStore,
            preparer: preparer,
            ledger: ledger,
            legacyReader: legacyReader,
            switching: SwitchProcedure(
                stateStore: switching.stateStore,
                ledger: switching.ledger,
                preparer: switching.preparer,
                importer: switching.importer,
                comparison: comparison,
                recorder: switching.recorder,
                legacyCurrencyCache: legacyCurrencyCache,
                sharedCurrencyCache: switching.sharedCurrencyCache,
                now: switching.now,
                recordSummary: switching.recordSummary
            ),
            now: now
        )
    }
}
