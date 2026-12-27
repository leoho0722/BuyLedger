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

    /// 使用者沒有同意收集時，刪除先前的版本留在裝置上、還沒傳出的紀錄；要在啟動的最前面呼叫
    ///
    /// Firebase 的傳送佇列在 SDK 載入後不到一秒就會送出，等到 `configure` 才刪除就來不及
    ///
    /// - Parameters:
    ///   - mode: 這次啟動的執行方式；單元測試與 UI 測試直接略過
    ///   - telemetryConsent: 保存的選擇；還沒選擇時也要刪除
    ///   - telemetryService: 刪除紀錄的操作
    static func discardRecordsWithoutConsent(
        mode: LaunchMode,
        telemetryConsent: TelemetryConsent,
        telemetryService: TelemetryService
    ) {
        guard mode == .standard, !telemetryConsent.isAllowed else {
            return
        }

        telemetryService.discardStoredRecords()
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

    /// 準備切換之前使用的 SwiftData，這時不開啟；帶 UI 測試啟動參數時改用測試準備的資料庫。每個行程只能呼叫一次
    ///
    /// - Parameter crashDiagnosticsClient: 資料庫打不開時記錄診斷訊息的操作
    /// - Returns: 這次啟動使用的 SwiftData，需要匯入時才由資料遷移開啟
    @MainActor
    static func prepareLegacyStore(
        crashDiagnosticsClient: CrashDiagnosticsClient
    ) -> LegacyStore {
#if DEBUG
        if let legacyStore = BLUITestHarness.prepareLegacyStoreIfNeeded() {
            return legacyStore
        }
        // Preview 匯入已載入範例資料的資料庫
        if RuntimeEnvironment.isPreview {
            return LegacyStore(source: .inMemory) {
                LegacyStore.Opening(database: BuyLedgerDatabase.previewValue, isAvailable: true)
            }
        }
#endif
        return makeLegacyStore(
            at: PersistenceContainer.storeURL,
            crashDiagnosticsClient: crashDiagnosticsClient
        )
    }

    /// 建立指定位置的 SwiftData，開啟時才建立容器；復原時從 Application Support 目錄搬移檔案
    ///
    /// - Parameters:
    ///   - storeURL: 資料庫檔案的位置
    ///   - crashDiagnosticsClient: 資料庫打不開時記錄診斷訊息的操作
    /// - Returns: 還沒有開啟的 SwiftData
    static func makeLegacyStore(
        at storeURL: URL,
        crashDiagnosticsClient: CrashDiagnosticsClient
    ) -> LegacyStore {
        LegacyStore(source: .file(storeURL)) {
            let bootstrap = PersistenceContainer.makeBootstrap(storeURL: storeURL)
            if case .degraded(let reason) = bootstrap.status {
                crashDiagnosticsClient.record("SwiftData store could not open: \(reason)")
            }
            return LegacyStore.Opening(
                database: BuyLedgerDatabase(
                    modelContainer: bootstrap.container,
                    storeLocation: .applicationSupport {
                        try FileManager.default.url(
                            for: .applicationSupportDirectory,
                            in: .userDomainMask,
                            appropriateFor: nil,
                            create: true
                        )
                    }
                ),
                isAvailable: bootstrap.status == .healthy
            )
        }
    }

    /// 建立資料遷移的服務；要在建立共用容器與準備 SwiftData 之後呼叫
    ///
    /// 同時組成幣別主檔服務並放進 `currencyMetadata`，平台功能之後才讀得到
    ///
    /// - Parameters:
    ///   - legacyStore: 切換之前使用的 SwiftData，需要匯入時才開啟
    ///   - platform: 這次啟動使用的系統功能與系統值
    ///   - currencyMetadata: 平台功能取用幣別主檔服務的位置
    ///   - configurationSignal: 啟動設定執行完的訊號，準備等到它才開始
    /// - Returns: 接好資料遷移的共用資料庫，以及依它組成的操作
    @MainActor
    static func prepareMigrationService(
        _ legacyStore: LegacyStore,
        platform: AppPlatform,
        currencyMetadata: DeferredCurrencyMetadata,
        configurationSignal: LaunchConfigurationSignal
    ) -> LaunchLedger {
        let environment = appSharedEnvironment()
        let reference = KotlinReference(environment)
        var assembly = MigrationAssembly(
            environment: environment,
            locations: platform.migrationFileLocations,
            legacyStore: legacyStore,
            appVersion: Bundle.appVersion,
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
            makeCurrencyCache(environment: reference, legacyStore: legacyStore)
        )
        currencyMetadata.provide(currencyMetadataService)
#if DEBUG
        BLUITestHarness.injectLedgerFaultsIfNeeded(into: environment)
#endif
        return LaunchLedger(
            environment: reference,
            migrationService: service,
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
    ///   - legacyStore: 切換之前使用的 SwiftData，打不開時由它隔離檔案
    ///   - ledger: 接好資料遷移的共用資料庫
    ///   - notifyForeground: 通知共用模組 App 回到前景
    /// - Returns: 交給每個視窗的 `AppCoordinator` 使用的物件
    @MainActor
    static func makeCoordinatorDependencies(
        platform: AppPlatform,
        legacyStore: LegacyStore,
        ledger: LaunchLedger,
        notifyForeground: @escaping () -> Void
    ) -> AppCoordinator.Dependencies {
        let environment = ledger.environment.object
        return AppCoordinator.Dependencies(
            session: makeSession(
                legacyStore: legacyStore,
                ledger: ledger,
                notifyForeground: notifyForeground
            ),
            factories: .live(environment: ledger.environment),
            activeWindow: ActiveWindowTracker(),
            photoService: makePhotoService(environment: environment, makeUUID: platform.makeUUID),
            photoLoader: .live(photosDirectory: platform.migrationFileLocations.photosDirectory),
            appVersion: Bundle.appVersion,
            clock: platform.clock
        )
    }

    /// 初始化 Firebase，並依使用者的選擇開關遙測；App Check 不受這個選擇影響
    ///
    /// - Parameters:
    ///   - mode: 這次啟動的執行方式
    ///   - telemetryConsent: 使用者是否同意收集使用情形、當機與執行速度的紀錄；還沒選擇時不收集
    ///   - firebaseSetupClient: 設定 Firebase 與 App Check 的操作
    ///   - telemetryService: 開關遙測的操作
    ///   - signal: 返回前一定會送出的訊號，資料遷移等到它才開始準備
    /// - Note: 單元測試與 UI 測試模式下直接略過，只送出訊號
    static func configure(
        mode: LaunchMode,
        telemetryConsent: TelemetryConsent,
        firebaseSetupClient: FirebaseSetupClient,
        telemetryService: TelemetryService,
        signal: LaunchConfigurationSignal
    ) {
        defer {
            // 略過的路徑也要送出，否則主內容一直不會出現
            signal.complete()
        }

        guard mode == .standard else {
            return
        }

        // 順序不可調換：遙測的初始狀態與 App Check 的提供者都要在初始化 Firebase 之前設定
        telemetryService.prepareCollection(telemetryConsent.isAllowed)
        firebaseSetupClient.installAppCheckProvider()
        firebaseSetupClient.configureApp()
        telemetryService.setCollectionAllowed(telemetryConsent.isAllowed)
    }
}

// MARK: - Private Method

private extension AppLaunchConfigurator {

    /// 建立啟動、App 鎖定與寫入失敗通知的共用狀態，建立時就要求啟動準備
    ///
    /// - Parameters:
    ///   - legacyStore: 切換之前使用的 SwiftData，打不開時由它隔離檔案
    ///   - ledger: 接好資料遷移的共用資料庫
    ///   - notifyForeground: 通知共用模組 App 回到前景
    /// - Returns: 所有視窗共用的一份
    /// - Note: 這時還讀不到場景階段；非使用中不會鎖定也不會要求驗證，第一個畫面出現時才換成實際的階段
    @MainActor
    static func makeSession(
        legacyStore: LegacyStore,
        ledger: LaunchLedger,
        notifyForeground: @escaping () -> Void
    ) -> AppSession {
        AppSession(
            storeFactory: .live(
                environment: ledger.environment,
                preparer: MigrationLaunchPreparer(
                    migrationService: ledger.migrationService,
                    initialGate: ledger.initialGate,
                    quarantineStore: PersistenceRecoveryService(database: legacyStore)
                        .quarantineStore
                )
            ),
            scenePhase: .inactive,
            migrationService: ledger.migrationService,
            currencyMetadataService: ledger.currencyMetadataService,
            notifyForeground: notifyForeground
        )
    }

    /// 決定幣別快取的位置；Preview 讀取範例資料庫裡不會過期的快取
    ///
    /// - Parameters:
    ///   - environment: App 的共用物件
    ///   - legacyStore: 切換之前使用的 SwiftData，在 Preview 是範例資料庫
    /// - Returns: 存放支援幣別清單的快取
    static func makeCurrencyCache(
        environment: KotlinReference<SharedEnvironment>,
        legacyStore: LegacyStore
    ) -> any CurrencyCacheProtocol {
#if DEBUG
        if RuntimeEnvironment.isPreview {
            // 之前的 Preview 已經切換過時，啟動準備不會開啟它
            legacyStore.open()
            return SwiftDataCurrencyCache(database: legacyStore)
        }
#endif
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
