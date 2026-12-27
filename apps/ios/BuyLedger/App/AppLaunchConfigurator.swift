//
//  AppLaunchConfigurator.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/5/25.
//

import BuyLedgerShared
import Foundation

/// App 啟動時的組裝步驟，由 App 進入點依序呼叫；正式 App 與 UI 測試走相同的步驟，只有收到的 `AppPlatform` 不同
enum AppLaunchConfigurator {}

// MARK: - Internal Method

extension AppLaunchConfigurator {

    /// 建立這次啟動使用的系統功能與系統值；帶 UI 測試啟動參數時是測試的替身，每個行程只能呼叫一次
    ///
    /// - Returns: 交給之後每個步驟的系統功能與系統值
    static func makePlatform() -> AppPlatform {
#if DEBUG
        let configuration = BLUITestConfiguration.current
        if configuration.isEnabled {
            return AppPlatform(configuration: configuration)
        }
        if RuntimeEnvironment.isPreview {
            return .previewValue
        }
#endif

        return AppPlatform()
    }

    /// 帶 UI 測試啟動參數時清除上一次啟動的資料並寫入測試的設定；要在建立共用容器之前呼叫
    ///
    /// - Parameter platform: 這次啟動使用的系統功能
    @MainActor
    static func prepareUITestEnvironmentIfNeeded(platform: AppPlatform) {
#if DEBUG
        BLUITestHarness.prepareEnvironmentIfNeeded(settingsService: platform.settingsService)
#endif
    }

    /// 產生建立共用容器的設定
    ///
    /// - Parameter platform: 這次啟動使用的檔案位置與固定的時間
    /// - Returns: 資料庫與照片的位置、要不要固定時間，以及能不能自行輸入 AI 摘要的模型
    static func makeSharedConfiguration(for platform: AppPlatform) -> SharedConfiguration {
#if DEBUG
        let allowsCustomAIModels = true
#else
        let allowsCustomAIModels = false
#endif
        let locations = platform.migrationFileLocations
        return SharedConfiguration(
            databaseDirectory: locations.sharedDatabaseDirectory.path,
            photosDirectory: locations.photosDirectory.path,
            clockEpochMillis: platform.fixedTime.map { EpochMilliseconds($0).value },
            allowsCustomAiModels: allowsCustomAIModels
        )
    }

    /// 建立共用 Kotlin 程式碼的全域容器，之後才能取用共用物件；每個行程只能呼叫一次
    ///
    /// - Parameters:
    ///   - configuration: 資料庫與照片的位置、要不要固定時間，以及能不能自行輸入 AI 摘要的模型
    ///   - bindings: 交給共用模組的平台功能
    /// - Returns: 是否由這次呼叫建立
    @discardableResult
    static func startSharedContainer(
        configuration: SharedConfiguration,
        bindings: IosPlatformBindings
    ) -> SharedStartResult {
        let result = initKoin(configuration: configuration, bindings: bindings)
        assert(result == .STARTED, "共用容器已經建立過")
        return result
    }

    /// 開啟 SwiftData 資料庫；帶 UI 測試啟動參數時改用測試準備的資料庫。每個行程只能呼叫一次
    ///
    /// - Returns: 這次啟動使用的資料庫
    @MainActor
    static func preparePersistence() -> LaunchPersistence {
#if DEBUG
        if let persistence = BLUITestHarness.prepareDatabaseIfNeeded() {
            return persistence
        }
#endif

        let bootstrap = PersistenceContainer.makeBootstrap()
#if DEBUG
        // Preview 使用已載入範例資料的資料庫
        if RuntimeEnvironment.isPreview {
            return LaunchPersistence(
                bootstrap: bootstrap,
                database: BuyLedgerDatabase.previewValue
            )
        }
#endif
        return LaunchPersistence(bootstrap: bootstrap)
    }

    /// 建立資料遷移的服務與重做寫入的方式；要在建立共用容器與開啟資料庫之後呼叫
    ///
    /// 同時組成幣別主檔服務並放進 `currencyMetadata`，平台功能之後才讀得到
    ///
    /// - Parameters:
    ///   - persistence: 這次啟動使用的資料庫
    ///   - platform: 這次啟動使用的系統功能與系統值
    ///   - currencyMetadata: 平台功能取用幣別主檔服務的位置
    ///   - configurationSignal: 啟動設定執行完的訊號，準備等到它才開始
    /// - Returns: 接好資料遷移的共用資料庫，以及依它組成的操作
    @MainActor
    static func prepareMigrationService(
        _ persistence: LaunchPersistence,
        platform: AppPlatform,
        currencyMetadata: DeferredCurrencyMetadata,
        configurationSignal: LaunchConfigurationSignal
    ) -> LaunchLedger {
        let environment = appSharedEnvironment()
        let reference = KotlinReference(environment)
        var assembly = MigrationAssembly(
            buildPrimaryStore: PrimaryLedgerStore.current,
            environment: environment,
            locations: platform.migrationFileLocations,
            database: persistence.database,
            legacyStore: persistence.legacyStore,
            appVersion: Bundle.appVersion,
            calendar: platform.calendar,
            now: platform.now,
            makeUUID: platform.makeUUID,
            recordSummary: platform.telemetryService.recordMigrationSummary
        )
#if DEBUG
        assembly.readAvailableCapacity = BLUITestHarness.availableCapacityReader(
            replacing: assembly.readAvailableCapacity
        )
        assembly.makeStateStore = BLUITestHarness.stateStoreFactory(
            replacing: assembly.makeStateStore,
            now: platform.now
        )
#endif
        let runtime = assembly.makeRuntime()
        var service = runtime.service
#if DEBUG
        service = BLUITestHarness.applyMigrationPolicy(to: service, environment: reference)
#endif
        service = deferPreparation(of: service) { await configurationSignal.wait() }
        let currencyMetadataService = platform.makeCurrencyMetadataService(
            makeCurrencyCache(environment: reference, database: persistence.database)
        )
        currencyMetadata.provide(currencyMetadataService)
#if DEBUG
        BLUITestHarness.injectLedgerFaultsIfNeeded(into: environment)
#endif
        return LaunchLedger(
            environment: reference,
            migrationService: service,
            requestPhotoRepair: runtime.mirroring.requestPhotoRepair,
            initialGate: runtime.initialGate,
            currencyMetadataService: currencyMetadataService
        )
    }

    /// 讓資料遷移等啟動設定執行完才開始準備，其他操作不變
    ///
    /// - Parameters:
    ///   - service: 資料遷移的服務
    ///   - waitForConfiguration: 等到啟動設定執行完
    /// - Returns: 可以提早要求準備的服務；等待期間取消時不會開始準備
    static func deferPreparation(
        of service: MigrationService,
        until waitForConfiguration: @escaping @Sendable () async -> Void
    ) -> MigrationService {
        var deferredService = service
        deferredService.prepare = {
            AsyncStream { continuation in
                let forwarding = Task {
                    defer { continuation.finish() }
                    await waitForConfiguration()
                    guard !Task.isCancelled else {
                        return
                    }

                    for await gate in service.prepare() {
                        continuation.yield(gate)
                    }
                }
                continuation.onTermination = { _ in
                    forwarding.cancel()
                }
            }
        }
        return deferredService
    }

    /// 建立所有視窗共用的物件並要求啟動準備，準備等啟動設定執行完才開始
    ///
    /// 要在建立資料遷移的服務之後呼叫，每個行程只能呼叫一次
    ///
    /// - Parameters:
    ///   - platform: 這次啟動使用的系統功能與系統值
    ///   - persistence: 這次啟動使用的資料庫
    ///   - ledger: 接好資料遷移的共用資料庫
    ///   - notifyForeground: 通知共用模組 App 回到前景
    /// - Returns: 交給每個視窗的 `AppCoordinator` 使用的物件
    @MainActor
    static func makeCoordinatorDependencies(
        platform: AppPlatform,
        persistence: LaunchPersistence,
        ledger: LaunchLedger,
        notifyForeground: @escaping () -> Void
    ) -> AppCoordinator.Dependencies {
        let environment = ledger.environment.object
        return AppCoordinator.Dependencies(
            session: makeSession(
                platform: platform,
                persistence: persistence,
                ledger: ledger,
                notifyForeground: notifyForeground
            ),
            factories: .live(environment: environment),
            languageSetting: AppLanguageSetting(language: platform.settingsService.load().language),
            activeWindow: ActiveWindowTracker(),
            photoService: makePhotoService(environment: environment, makeUUID: platform.makeUUID),
            photoLoader: .live(
                photosDirectory: platform.migrationFileLocations.photosDirectory,
                requestPhotoRepair: ledger.requestPhotoRepair
            ),
            appVersion: Bundle.appVersion,
            clock: platform.clock
        )
    }

    /// 初始化 Firebase 並強制開啟遙測，不讀取任何使用者偏好；資料庫開不起來時另外回報給崩潰診斷
    ///
    /// - Parameters:
    ///   - mode: 這次啟動的執行方式
    ///   - firebaseSetupClient: 設定 Firebase 與 App Check 的操作
    ///   - telemetryService: 啟用遙測的操作
    ///   - crashDiagnosticsClient: 記錄診斷訊息的操作
    ///   - persistenceStatus: SwiftData 資料庫開不開得起來
    ///   - signal: 返回前一定會送出的訊號，資料遷移等到它才開始準備
    /// - Note: 單元測試與 UI 測試模式下直接略過，只送出訊號
    static func configure(
        mode: LaunchMode,
        firebaseSetupClient: FirebaseSetupClient,
        telemetryService: TelemetryService,
        crashDiagnosticsClient: CrashDiagnosticsClient,
        persistenceStatus: PersistenceContainer.Status,
        signal: LaunchConfigurationSignal
    ) {
        defer {
            // 略過的路徑也要送出，否則主內容一直不會出現
            signal.complete()
        }

        guard mode == .standard else {
            return
        }

        // 順序不可調換：Performance 的初始狀態與 App Check 的提供者都要在初始化 Firebase 之前設定
        telemetryService.enablePreInitializationCollection()
        firebaseSetupClient.installAppCheckProvider()
        firebaseSetupClient.configureApp()
        telemetryService.enableCollection()

        if case .degraded(let reason) = persistenceStatus {
            crashDiagnosticsClient.record("SwiftData store could not open: \(reason)")
        }
    }
}

// MARK: - Private Method

private extension AppLaunchConfigurator {

    /// 建立啟動、App 鎖定與寫入失敗通知的共用狀態，建立時就要求啟動準備
    ///
    /// - Parameters:
    ///   - platform: 這次啟動使用的系統功能與系統值
    ///   - persistence: 這次啟動使用的資料庫，打不開時由它隔離檔案
    ///   - ledger: 接好資料遷移的共用資料庫
    ///   - notifyForeground: 通知共用模組 App 回到前景
    /// - Returns: 所有視窗共用的一份
    /// - Note: 這時還讀不到場景階段；非使用中不會鎖定也不會要求驗證，第一個畫面出現時才換成實際的階段
    @MainActor
    static func makeSession(
        platform: AppPlatform,
        persistence: LaunchPersistence,
        ledger: LaunchLedger,
        notifyForeground: @escaping () -> Void
    ) -> AppSession {
        AppSession(
            storeFactory: .live(
                environment: ledger.environment.object,
                preparer: MigrationLaunchPreparer(
                    migrationService: ledger.migrationService,
                    initialGate: ledger.initialGate,
                    quarantineStore: PersistenceRecoveryService(database: persistence.database)
                        .quarantineStore
                )
            ),
            scenePhase: .inactive,
            migrationService: ledger.migrationService,
            currencyMetadataService: ledger.currencyMetadataService,
            notifyForeground: notifyForeground,
            now: platform.now
        )
    }

    /// 決定幣別快取的位置；Preview 讀取範例資料庫裡不會過期的快取
    ///
    /// - Parameters:
    ///   - environment: App 的共用物件
    ///   - database: 這次啟動使用的 SwiftData 資料庫
    /// - Returns: 存放支援幣別清單的快取
    static func makeCurrencyCache(
        environment: KotlinReference<SharedEnvironment>,
        database: any BuyLedgerDatabaseProtocol
    ) -> any CurrencyCacheProtocol {
        if RuntimeEnvironment.isPreview {
            return SwiftDataCurrencyCache(database: database)
        }
        return SharedCurrencyCache(environment: environment)
    }

    /// 建立匯入照片與刪除暫存檔的操作；帶 UI 測試啟動參數時改用不讀系統照片的替身
    ///
    /// - Parameters:
    ///   - environment: App 的共用物件
    ///   - makeUUID: 產生照片編號
    /// - Returns: 所有視窗共用的照片操作
    @MainActor
    static func makePhotoService(
        environment: SharedEnvironment,
        makeUUID: @escaping @Sendable () -> UUID
    ) -> PhotoService {
        let writer = StagedPhotoWriter(environment: environment, makeUUID: makeUUID)
        let service = PhotoService.live(writer: writer)
#if DEBUG
        return BLUITestHarness.photoService(replacing: service, writer: writer)
#else
        return service
#endif
    }
}
