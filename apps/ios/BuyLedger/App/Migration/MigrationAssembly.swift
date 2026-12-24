//
//  MigrationAssembly.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/24.
//

import BuyLedgerShared
import Foundation

/// 組裝資料遷移的引擎與服務；整個 App 只建立一次，遷移工作才會依序執行
struct MigrationAssembly {

    // MARK: - Properties

    /// 共用模組的物件，儲存位置要和 `locations` 相同
    let environment: SharedEnvironment

    /// 遷移檔案的位置
    let locations: MigrationFileLocations

    /// SwiftData 的資料庫
    let database: any BuyLedgerDatabaseProtocol

    /// 匯入時讀取的 SwiftData 資料庫，不能使用時為 `nil`，這時不匯入
    let legacyStore: LegacyStoreSource?

    /// 目前的 App 版本與組建版號
    let appVersion: String

    /// 取得目前時間
    let now: @Sendable () -> Date

    /// 產生識別碼
    let makeUUID: @Sendable () -> UUID

    /// 記錄一次匯入的摘要
    let recordSummary: @Sendable (MigrationImportSummary) -> Void

    /// 讀取指定位置可以用來保存重要資料的空間，讀不到時為 `nil`
    var readAvailableCapacity: @Sendable (URL) -> Int64? = { directory in
        let key = URLResourceKey.volumeAvailableCapacityForImportantUsageKey
        // 失敗時不匯入，下次啟動再檢查
        let values = try? directory.resourceValues(forKeys: [key])
        return values?.volumeAvailableCapacityForImportantUsage
    }
}

// MARK: - Internal Method

extension MigrationAssembly {

    /// 建立遷移服務、它使用的引擎，以及重做寫入的方式
    ///
    /// - Returns: 一次啟動使用的遷移物件
    func makeRuntime() -> MigrationRuntime {
        let operations = makeOperations()
        let engine = MigrationEngine(mode: .notImported) { request, updateMode in
            await operations.perform(request, updateMode: updateMode)
        }
        let reporter = MigrationReporter(database: database, ledger: operations.ledger)
        return MigrationRuntime(
            service: MigrationService(
                prepare: {
                    engine.send(.prepareLedger)
                    await engine.waitUntilIdle()
                },
                send: { engine.send($0) },
                modes: { engine.modes() },
                report: { await reporter.makeReport() }
            ),
            mirroring: LedgerMirroring(
                coordinator: operations.coordinator,
                environment: operations.ledger.environment,
                recordWrite: operations.ledger.recordWrite
            )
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
        let stateStore = MigrationStateStore(
            directory: locations.rootDirectory,
            writerBuild: appVersion
        )
        let coordinator = LedgerWriteCoordinator(stateStore: stateStore)
        return MigrationOperations(
            isLegacyStoreAvailable: legacyStore != nil,
            stateStore: stateStore,
            ledger: ledger,
            coordinator: coordinator,
            importer: LegacyStoreImporter(
                storeFile: legacyStoreURL.map { makeStoreFile(at: $0) },
                exporter: LegacyLedgerExporter(
                    database: database,
                    coordinator: coordinator,
                    makeUUID: makeUUID,
                    appVersion: appVersion
                ),
                ledger: ledger,
                now: now,
                recordSummary: recordSummary
            ),
            locations: locations,
            now: now
        )
    }
}

// MARK: - Private Method

private extension MigrationAssembly {

    /// SwiftData 的資料庫檔案，不能使用或資料只在記憶體時為 `nil`
    var legacyStoreURL: URL? {
        guard case .file(let url) = legacyStore else {
            return nil
        }
        return url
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
