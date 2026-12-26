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

    /// 依狀態檔所在的目錄與目前的版本建立讀寫狀態檔的物件
    var makeStateStore: @Sendable (URL, String) -> MigrationStateStore = { directory, writerBuild in
        MigrationStateStore(directory: directory, writerBuild: writerBuild)
    }

    /// 在第二個資料庫重做寫入的優先權；預設讓畫面與使用者的操作先執行
    var writeBackPriority = TaskPriority.utility
}

// MARK: - Internal Method

extension MigrationAssembly {

    /// 建立遷移服務與它使用的引擎，並接上在 SwiftData 重做寫入的掛勾
    ///
    /// - Returns: 一次啟動使用的遷移物件
    /// - Important: 同一個 `environment` 只能呼叫一次
    func makeRuntime() -> MigrationRuntime {
        let operations = makeOperations()
        let coordinator = operations.coordinator
        let ledger = operations.ledger
        let initialGate = operations.launch.initialGate
        let engine = MigrationEngine(initialGate: initialGate) { request, update in
            await operations.perform(request, update: update)
        }
        attachWriteBack(to: coordinator) { operationName, outcome in
            await ledger.recordWrite(operationName, outcome)
            if outcome != .same {
                engine.send(.compareStores)
            }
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
                requestComparison: { engine.send(.compareStores) },
                requestPhotoRepair: { orderID in
                    guard coordinator.primaryStore == .shared,
                          let status = await ledger.status(),
                          !status.orderIDsMissingPhotos.contains(orderID) else {
                        return
                    }
                    engine.send(.compareStores)
                }
            ),
            initialGate: initialGate
        )
    }

    /// 讓共用資料庫的每筆寫入，依提交的順序在 SwiftData 重做；接上之前的寫入都失敗
    ///
    /// - Parameters:
    ///   - coordinator: 記住序號，並依序重做寫入
    ///   - recordWrite: 記錄一次重做的結果
    func attachWriteBack(
        to coordinator: LedgerWriteCoordinator,
        recordWrite: @escaping LedgerWriteBackHook.RecordWrite
    ) {
        let writeBack = LedgerWriteBack(database: database)
        let hook = LedgerWriteBackHook(
            coordinator: coordinator,
            replay: { operation in await writeBack.replay(operation.object) },
            recordWrite: recordWrite
        )
        let isAttached = environment.ledgerWriter().attachWriteBack(writeBack: hook)
        precondition(isAttached, "同一組共用物件只能接上一次寫回掛勾")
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
        let coordinator = LedgerWriteCoordinator(
            stateStore: stateStore,
            writer: KotlinReference(environment.ledgerWriter()),
            writeBackPriority: writeBackPriority
        )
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
        let readProbes = makeReadProbes(coordinator: coordinator, ledger: ledger)
        let comparison = LedgerComparison(
            coordinator: coordinator,
            legacyReader: legacyReader,
            sharedReader: sharedReader,
            readProbes: readProbes
        )
        let formulaCheck = FormulaCheck(
            ledger: ledger,
            monthlyProbe: monthlyFormulaProbe,
            deviceCalendar: calendar
        )
        let photoRestorer = LedgerPhotoRestorer(
            inspector: sharedReader.inspector,
            ledger: KotlinReference(environment.migrationLedger()),
            database: database,
            makeUUID: makeUUID
        )
        let reverseAlignment = ReverseAlignment(
            inspector: sharedReader.inspector,
            journal: KotlinReference(environment.landingJournal()),
            database: database
        )
        let backup = LegacyStoreBackup(storeFile: storeFile, purpose: .landing)
        return MigrationOperations(
            isLegacyStoreAvailable: legacyStore != nil,
            stateStore: stateStore,
            ledger: ledger,
            preparer: preparer,
            launch: makeLaunchPreparation(
                preparer: preparer,
                backup: backup,
                landing: LandingProcedure(
                    stateStore: stateStore,
                    ledger: ledger,
                    backup: backup,
                    sharedReader: sharedReader,
                    photoRestorer: photoRestorer,
                    alignment: reverseAlignment,
                    coordinator: coordinator,
                    now: now,
                    recordSummary: recordSummary
                ),
                switching: makeSwitchProcedure(
                    preparer: preparer,
                    importer: importer,
                    comparison: comparison
                )
            ),
            coordinator: coordinator,
            importer: importer,
            comparison: comparison,
            alignment: AlignmentProcedure(
                ledger: ledger,
                coordinator: coordinator,
                backup: LegacyStoreBackup(storeFile: storeFile, purpose: .alignment),
                sharedReader: sharedReader,
                legacyReader: legacyReader,
                readProbes: readProbes,
                photoRestorer: photoRestorer,
                alignment: reverseAlignment,
                formulaCheck: formulaCheck,
                now: now,
                recordSummary: recordSummary
            ),
            formulaCheck: formulaCheck,
            reporter: MigrationReporter(
                isLegacyStoreAvailable: legacyStore != nil,
                legacyReader: legacyReader,
                preparer: preparer
            ),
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

    /// 建立主內容出現之前的準備
    ///
    /// - Parameters:
    ///   - preparer: 開啟與移開共用資料庫的方式
    ///   - backup: 改回以 SwiftData 為主之前的冷備份
    ///   - landing: 把共用資料庫的資料寫回 SwiftData 的流程
    ///   - switching: 改以共用資料庫為主的流程
    /// - Returns: 主內容出現之前的準備
    func makeLaunchPreparation(
        preparer: LedgerPreparer,
        backup: LegacyStoreBackup,
        landing: LandingProcedure,
        switching: SwitchProcedure
    ) -> LaunchPreparation {
        LaunchPreparation(
            buildPrimaryStore: buildPrimaryStore,
            isLegacyStoreAvailable: legacyStore != nil,
            stateStore: preparer.stateStore,
            preparer: preparer,
            ledger: preparer.ledger,
            legacyReader: LegacyLedgerReader(database: database),
            landing: landing,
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
        SwitchProcedure(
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
            legacyCurrencyCache: SwiftDataCurrencyCache(database: database),
            sharedCurrencyCache: SharedCurrencyCache(environment: preparer.ledger.environment),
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
        // 探針只讀取，不會要求比對
        let mirroring = LedgerMirroring(
            coordinator: coordinator,
            requestComparison: {},
            requestPhotoRepair: { _ in }
        )
        let orders = OrderMirror(
            database: database,
            environment: ledger.environment,
            mirroring: mirroring,
            makeUUID: makeUUID
        )
        let lookups = LookupMirror(
            database: database,
            environment: ledger.environment,
            mirroring: mirroring
        )
        let campaigns = CampaignMirror(
            database: database,
            environment: ledger.environment,
            mirroring: mirroring
        )
        return orders.readProbes + lookups.readProbes + campaigns.readProbes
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
