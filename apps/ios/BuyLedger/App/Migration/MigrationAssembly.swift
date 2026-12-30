//
//  MigrationAssembly.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/24.
//

import BuyLedgerShared
import BuyLedgerSharedData
import Foundation

/// 組裝資料遷移的引擎與服務；整個 App 只建立一次，遷移工作才會依序執行
struct MigrationAssembly {

    // MARK: - Properties

    /// 共用模組的物件，儲存位置要和 `locations` 相同
    let environment: SharedEnvironment

    /// 遷移檔案的位置
    let locations: MigrationFileLocations

    /// 切換之前使用的 SwiftData；只有要匯入時才開啟
    let legacyStore: LegacyStore

    /// 目前的 App 版本與組建版號
    let appVersion: String

    /// 取得目前時間
    let now: @Sendable () -> Date

    /// 產生識別碼
    let makeUUID: @Sendable () -> UUID

    /// 記錄一件遷移工作的摘要
    let recordSummary: @Sendable (MigrationSummary) -> Void

    /// 讀取指定位置可以用來保存重要資料的空間，讀不到時為 `nil`
    var readAvailableCapacity: @Sendable (URL) -> Int64? = { directory in
        let key = URLResourceKey.volumeAvailableCapacityForImportantUsageKey
        // 失敗時不匯入，下次啟動再檢查
        let values = try? directory.resourceValues(forKeys: [key])
        return values?.volumeAvailableCapacityForImportantUsage
    }

    /// 依狀態檔所在的目錄與目前的版本建立讀寫狀態檔的物件
    var makeStateStore: @Sendable (URL, String) -> MigrationStateStore = { directory, writerBuild in
        MigrationStateStore(directory: directory, writerBuild: writerBuild)
    }
}

// MARK: - Internal Method

extension MigrationAssembly {

    /// 建立遷移服務與它使用的引擎
    ///
    /// - Returns: 一次啟動使用的遷移物件
    func makeRuntime() -> MigrationRuntime {
        let operations = makeOperations()
        let initialGate = operations.launch.initialGate
        let engine = MigrationEngine(initialGate: initialGate) { request, update in
            await operations.perform(request, update: update)
        }
        return MigrationRuntime(
            service: MigrationService(
                prepare: {
                    engine.send(.prepareLedger)
                    return engine.launchGates()
                },
                send: { engine.send($0) },
                statuses: { engine.statuses() },
                waitUntilIdle: { await engine.waitUntilIdle() }
            ),
            initialGate: initialGate
        )
    }

    /// 建立引擎交付工作時執行的操作，並備妥放遷移檔案的目錄
    ///
    /// - Returns: 遷移的操作
    func makeOperations() -> MigrationOperations {
        // 建立失敗時狀態檔會寫不進去，由執行工作的結果回報
        try? FileManager.default.createDirectory(
            at: locations.rootDirectory,
            withIntermediateDirectories: true
        )
        let ledger = SharedLedger(environment: KotlinReference(environment))
        let stateStore = makeStateStore(locations.rootDirectory, appVersion)
        let preparer = LedgerPreparer(
            stateStore: stateStore,
            ledger: ledger,
            locations: locations,
            now: now
        )
        let importer = LegacyStoreImporter(
            storeFile: legacyStore.fileURL.map { makeStoreFile(at: $0) },
            exporter: LegacyLedgerExporter(
                database: legacyStore,
                makeUUID: makeUUID,
                appVersion: appVersion
            ),
            preparer: preparer,
            now: now,
            recordSummary: recordSummary
        )
        return MigrationOperations(
            stateStore: stateStore,
            ledger: ledger,
            preparer: preparer,
            launch: makeLaunchPreparation(preparer: preparer, importer: importer),
            importer: importer,
            backupRetention: ColdBackupRetention(backup: importer.storeFile?.backup, now: now),
            reporter: MigrationReporter(
                legacyStore: legacyStore,
                legacyReader: LegacyLedgerReader(database: legacyStore),
                preparer: preparer
            )
        )
    }
}

// MARK: - Private Method

private extension MigrationAssembly {

    /// 建立主內容出現之前的準備
    ///
    /// - Parameters:
    ///   - preparer: 開啟與移開共用資料庫的方式
    ///   - importer: 把 SwiftData 匯入共用資料庫的方式
    /// - Returns: 主內容出現之前的準備
    func makeLaunchPreparation(
        preparer: LedgerPreparer,
        importer: LegacyStoreImporter
    ) -> LaunchPreparation {
        LaunchPreparation(
            legacyStore: legacyStore,
            stateStore: preparer.stateStore,
            preparer: preparer,
            ledger: preparer.ledger,
            legacyReader: LegacyLedgerReader(database: legacyStore),
            switching: makeSwitchProcedure(preparer: preparer, importer: importer),
            now: now
        )
    }

    /// 建立改以共用資料庫為主的流程
    ///
    /// - Parameters:
    ///   - preparer: 開啟與移開共用資料庫的方式
    ///   - importer: 把 SwiftData 匯入共用資料庫的方式
    /// - Returns: 切換的流程
    func makeSwitchProcedure(
        preparer: LedgerPreparer,
        importer: LegacyStoreImporter
    ) -> SwitchProcedure {
        SwitchProcedure(
            stateStore: preparer.stateStore,
            ledger: preparer.ledger,
            preparer: preparer,
            importer: importer,
            comparison: LedgerComparison(
                legacyReader: LegacyLedgerReader(database: legacyStore),
                sharedReader: SharedLedgerReader(
                    inspector: KotlinReference(environment.ledgerInspector())
                ),
                readProbes: makeReadProbes(environment: preparer.ledger.environment)
            ),
            recorder: PrimarySwitchRecorder(
                stateStore: preparer.stateStore,
                ledger: preparer.ledger,
                now: now
            ),
            legacyCurrencyCache: SwiftDataCurrencyCache(database: legacyStore),
            sharedCurrencyCache: SharedCurrencyCache(environment: preparer.ledger.environment),
            now: now,
            recordSummary: recordSummary
        )
    }

    /// 建立訂單、主檔與開團的讀取探針
    ///
    /// - Parameter environment: 共用模組的物件
    /// - Returns: 比較兩邊讀取結果的探針
    func makeReadProbes(environment: KotlinReference<SharedEnvironment>) -> [LedgerReadProbe] {
        OrderReadComparison(database: legacyStore, environment: environment).readProbes
            + LookupReadComparison(database: legacyStore, environment: environment).readProbes
            + CampaignReadComparison(database: legacyStore, environment: environment).readProbes
    }

    /// 建立 SwiftData 資料庫檔案的檢查與備份方式
    ///
    /// - Parameter url: 資料庫檔案的位置
    /// - Returns: 資料庫檔案
    func makeStoreFile(at url: URL) -> LegacyStoreFile {
        LegacyStoreFile(
            url: url,
            backup: MigrationColdBackup(
                storeURL: url,
                directory: locations.backupsDirectory,
                now: now
            ),
            readAvailableCapacity: readAvailableCapacity
        )
    }
}
