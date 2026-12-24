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
    ///   - now: 取得目前時間的方式，沒有指定時維持原本的
    /// - Returns: 換掉之後的操作
    func replacing(
        storeFile: LegacyStoreFile? = nil,
        readProbes: [LedgerReadProbe]? = nil,
        now: (@Sendable () -> Date)? = nil
    ) -> Self {
        Self(
            isLegacyStoreAvailable: isLegacyStoreAvailable,
            stateStore: stateStore,
            ledger: ledger,
            preparer: preparer,
            launch: launch,
            coordinator: coordinator,
            importer: LegacyStoreImporter(
                storeFile: storeFile ?? importer.storeFile,
                exporter: importer.exporter,
                preparer: importer.preparer,
                now: importer.now,
                recordSummary: importer.recordSummary
            ),
            comparison: LedgerComparison(
                coordinator: coordinator,
                legacyReader: comparison.legacyReader,
                sharedReader: comparison.sharedReader,
                readProbes: readProbes ?? comparison.readProbes
            ),
            formulaCheck: formulaCheck,
            reporter: reporter,
            calendar: calendar,
            now: now ?? self.now,
            recordSummary: recordSummary
        )
    }
}
