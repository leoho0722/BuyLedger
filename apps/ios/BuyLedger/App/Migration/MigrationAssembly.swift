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

    /// 這個版本要以哪一個資料庫為主
    let buildPrimaryStore: MigrationPrimaryStore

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

    /// 裝置的曆法與時區，判斷今天是否比對過，也用來劃分對照公式的月份
    let calendar: Calendar

    /// 取得目前時間
    let now: @Sendable () -> Date

    /// 產生識別碼
    let makeUUID: @Sendable () -> UUID

    /// 對照各月份合計的方式，App 端的公式由總覽提供
    let monthlyFormulaProbe: MonthlyFormulaProbe

    /// 記錄一件遷移工作的摘要
    let recordSummary: @Sendable (MigrationSummary) -> Void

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
        let coordinator = operations.coordinator
        let ledger = operations.ledger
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
                waitUntilIdle: {
                    // 重做的結果可能要求比對，比對期間的寫入又要等比對結束才重做
                    repeat {
                        await coordinator.waitUntilIdle()
                        await engine.waitUntilIdle()
                        await coordinator.waitUntilIdle()
                    } while !engine.isIdle
                }
            ),
            mirroring: LedgerMirroring(
                coordinator: coordinator,
                environment: ledger.environment,
                recordWrite: { operationName, outcome in
                    await ledger.recordWrite(operationName, outcome)
                    if outcome != .same {
                        engine.send(.compareStores)
                    }
                }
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
        let stateStore = MigrationStateStore(
            directory: locations.rootDirectory,
            writerBuild: appVersion
        )
        let coordinator = LedgerWriteCoordinator(stateStore: stateStore)
        let preparer = LedgerPreparer(
            stateStore: stateStore,
            ledger: ledger,
            coordinator: coordinator,
            locations: locations,
            now: now
        )
        let legacyReader = LegacyLedgerReader(database: database)
        let sharedReader = SharedLedgerReader(
            inspector: KotlinReference(environment.ledgerInspector())
        )
        let storeFile = legacyStoreURL.map { makeStoreFile(at: $0) }
        let importer = LegacyStoreImporter(
            storeFile: storeFile,
            exporter: LegacyLedgerExporter(
                database: database,
                coordinator: coordinator,
                makeUUID: makeUUID,
                appVersion: appVersion
            ),
            preparer: preparer,
            now: now,
            recordSummary: recordSummary
        )
        let comparison = LedgerComparison(
            coordinator: coordinator,
            legacyReader: legacyReader,
            sharedReader: sharedReader,
            readProbes: makeReadProbes(coordinator: coordinator, ledger: ledger)
        )
        return MigrationOperations(
            isLegacyStoreAvailable: legacyStore != nil,
            stateStore: stateStore,
            ledger: ledger,
            preparer: preparer,
            launch: makeLaunchPreparation(
                preparer: preparer,
                storeFile: storeFile,
                sharedReader: sharedReader,
                switching: makeSwitchProcedure(
                    preparer: preparer,
                    importer: importer,
                    comparison: comparison
                )
            ),
            coordinator: coordinator,
            importer: importer,
            comparison: comparison,
            formulaCheck: FormulaCheck(
                ledger: ledger,
                monthlyProbe: monthlyFormulaProbe,
                deviceCalendar: calendar
            ),
            reporter: MigrationReporter(legacyReader: legacyReader, preparer: preparer),
            calendar: calendar,
            now: now,
            recordSummary: recordSummary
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

    /// 建立主內容出現之前的準備，包含把資料寫回 SwiftData 的流程
    ///
    /// - Parameters:
    ///   - preparer: 開啟與移開共用資料庫的方式
    ///   - storeFile: SwiftData 的資料庫檔案，資料只在記憶體時為 `nil`
    ///   - sharedReader: 讀取共用資料庫的方式
    ///   - switching: 改以共用資料庫為主的方式
    /// - Returns: 主內容出現之前的準備
    func makeLaunchPreparation(
        preparer: LedgerPreparer,
        storeFile: LegacyStoreFile?,
        sharedReader: SharedLedgerReader,
        switching: SwitchProcedure
    ) -> LaunchPreparation {
        let backup = LandingBackup(storeFile: storeFile)
        return LaunchPreparation(
            buildPrimaryStore: buildPrimaryStore,
            isLegacyStoreAvailable: legacyStore != nil,
            stateStore: preparer.stateStore,
            preparer: preparer,
            ledger: preparer.ledger,
            legacyReader: LegacyLedgerReader(database: database),
            landing: LandingProcedure(
                stateStore: preparer.stateStore,
                ledger: preparer.ledger,
                backup: backup,
                sharedReader: sharedReader,
                photoRestorer: LedgerPhotoRestorer(
                    inspector: sharedReader.inspector,
                    ledger: KotlinReference(environment.migrationLedger()),
                    database: database,
                    makeUUID: makeUUID
                ),
                alignment: ReverseAlignment(
                    inspector: sharedReader.inspector,
                    journal: KotlinReference(environment.landingJournal()),
                    database: database
                ),
                coordinator: preparer.coordinator,
                now: now,
                recordSummary: recordSummary
            ),
            switching: switching,
            continuation: LegacyStoreContinuation(
                stateStore: preparer.stateStore,
                preparer: preparer,
                backup: backup,
                now: now
            )
        )
    }

    /// 建立改以共用資料庫為主的流程
    ///
    /// - Parameters:
    ///   - preparer: 開啟與移開共用資料庫的方式
    ///   - importer: 把 SwiftData 匯入共用資料庫的方式
    ///   - comparison: 比對兩個資料庫的方式
    /// - Returns: 切換的流程
    func makeSwitchProcedure(
        preparer: LedgerPreparer,
        importer: LegacyStoreImporter,
        comparison: LedgerComparison
    ) -> SwitchProcedure {
        let legacyCache = SwiftDataCurrencyCache(database: database)
        let sharedCache = SharedCurrencyCache(environment: preparer.ledger.environment)
        return SwitchProcedure(
            stateStore: preparer.stateStore,
            ledger: preparer.ledger,
            preparer: preparer,
            coordinator: preparer.coordinator,
            importer: importer,
            comparison: comparison,
            recorder: PrimarySwitchRecorder(
                stateStore: preparer.stateStore,
                ledger: preparer.ledger,
                now: now
            ),
            copyCurrencyCache: {
                do throws(PersistenceError) {
                    try await sharedCache.copy(from: legacyCache)
                    return true
                } catch {
                    AppLogger.persistence.error("幣別快取沒有複製：\(String(describing: error))")
                    return false
                }
            },
            now: now,
            recordSummary: recordSummary
        )
    }

    /// 建立三個 Service 的讀取探針
    ///
    /// - Parameters:
    ///   - coordinator: 依序執行寫入
    ///   - ledger: 共用資料庫
    /// - Returns: 比較兩邊讀取結果的探針
    func makeReadProbes(
        coordinator: LedgerWriteCoordinator,
        ledger: SharedLedger
    ) -> [LedgerReadProbe] {
        // 探針只讀取，不會記錄重做的寫入
        let mirroring = LedgerMirroring(
            coordinator: coordinator,
            environment: ledger.environment,
            recordWrite: { _, _ in }
        )
        return OrderMirror(database: database, mirroring: mirroring, makeUUID: makeUUID).readProbes
            + LookupMirror(database: database, mirroring: mirroring).readProbes
            + CampaignMirror(database: database, mirroring: mirroring).readProbes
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
