//
//  MigrationOperations+TestSupport.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/24.
//

import Foundation

@testable import BuyLedger

extension MigrationOperations {

    /// 換掉部分元件，其他元件維持相同
    ///
    /// - Parameters:
    ///   - storeFile: 匯入時檢查與備份的資料庫檔案，沒有指定時維持原本的
    ///   - readProbes: 新的讀取探針，沒有指定時維持原本的
    ///   - legacyCurrencyCache: 切換時複製的幣別快取，沒有指定時維持原本的
    ///   - now: 取得目前時間的方式，沒有指定時維持原本的
    /// - Returns: 換掉之後的操作
    func replacing(
        storeFile: LegacyStoreFile? = nil,
        readProbes: [LedgerReadProbe]? = nil,
        legacyCurrencyCache: (any CurrencyCacheProtocol)? = nil,
        now: (@Sendable () -> Date)? = nil
    ) -> Self {
        let comparison = LedgerComparison(
            coordinator: coordinator,
            legacyReader: comparison.legacyReader,
            sharedReader: comparison.sharedReader,
            readProbes: readProbes ?? comparison.readProbes
        )
        return Self(
            isLegacyStoreAvailable: isLegacyStoreAvailable,
            stateStore: stateStore,
            ledger: ledger,
            preparer: preparer,
            launch: launch.replacing(
                comparison: comparison,
                legacyCurrencyCache: legacyCurrencyCache
                    ?? launch.switching.legacyCurrencyCache
            ),
            coordinator: coordinator,
            importer: LegacyStoreImporter(
                storeFile: storeFile ?? importer.storeFile,
                exporter: importer.exporter,
                preparer: importer.preparer,
                now: importer.now,
                recordSummary: importer.recordSummary
            ),
            comparison: comparison,
            alignment: alignment.replacing(readProbes: comparison.readProbes),
            formulaCheck: formulaCheck,
            reporter: reporter,
            calendar: calendar,
            now: now ?? self.now,
            recordSummary: recordSummary
        )
    }
}

extension AlignmentProcedure {

    /// 換掉讀取探針，其他元件維持相同
    ///
    /// - Parameter readProbes: 新的讀取探針
    /// - Returns: 換掉之後的對齊流程
    func replacing(readProbes: [LedgerReadProbe]) -> Self {
        Self(
            ledger: ledger,
            coordinator: coordinator,
            backup: backup,
            sharedReader: sharedReader,
            legacyReader: legacyReader,
            readProbes: readProbes,
            photoRestorer: photoRestorer,
            alignment: alignment,
            formulaCheck: formulaCheck,
            now: now,
            recordSummary: recordSummary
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
            buildPrimaryStore: buildPrimaryStore,
            isLegacyStoreAvailable: isLegacyStoreAvailable,
            stateStore: stateStore,
            preparer: preparer,
            ledger: ledger,
            legacyReader: legacyReader,
            landing: landing,
            switching: SwitchProcedure(
                stateStore: switching.stateStore,
                ledger: switching.ledger,
                preparer: switching.preparer,
                coordinator: switching.coordinator,
                importer: switching.importer,
                comparison: comparison,
                recorder: switching.recorder,
                legacyCurrencyCache: legacyCurrencyCache,
                sharedCurrencyCache: switching.sharedCurrencyCache,
                now: switching.now,
                recordSummary: switching.recordSummary
            ),
            continuation: continuation
        )
    }
}
