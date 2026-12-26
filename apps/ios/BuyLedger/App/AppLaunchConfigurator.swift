//
//  AppLaunchConfigurator.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/5/25.
//

import BuyLedgerShared
import ComposableArchitecture
import FirebaseCore
import Foundation

/// 集中管理 App 啟動時的各項服務初始化
enum AppLaunchConfigurator {}

// MARK: - Computed Properties

extension AppLaunchConfigurator {

    /// 資料遷移使用的檔案位置；UI 測試使用自己的目錄，不碰正式資料
    static var migrationFileLocations: MigrationFileLocations {
#if DEBUG
        let configuration = BLUITestConfiguration.current
        if configuration.isEnabled {
            return configuration.migrationFileLocations
        }
#endif

        return .production
    }

    /// 建立共用容器的設定；UI 測試固定日期時 Kotlin 的時鐘一起固定，兩端才不會有兩個「現在」
    static var sharedConfiguration: SharedConfiguration {
        var fixedTime: EpochMilliseconds?
#if DEBUG
        let configuration = BLUITestConfiguration.current
        if configuration.isEnabled {
            fixedTime = EpochMilliseconds(configuration.referenceDate)
        }
#endif

        let locations = migrationFileLocations
        return SharedConfiguration(
            databaseDirectory: locations.sharedDatabaseDirectory.path,
            photosDirectory: locations.photosDirectory.path,
            clockEpochMillis: fixedTime?.value
        )
    }
}

// MARK: - Internal Method

extension AppLaunchConfigurator {

    /// 帶 UI 測試啟動參數時清除上一次啟動的資料並替換依賴；要在建立共用容器之前呼叫
    @MainActor
    static func prepareUITestEnvironmentIfNeeded() {
#if DEBUG
        BLUITestHarness.prepareEnvironmentIfNeeded()
#endif
    }

    /// 建立共用 Kotlin 程式碼的全域容器，之後才能取用共用物件；每個行程只能呼叫一次
    ///
    /// - Parameters:
    ///   - configuration: 資料庫與照片的位置，以及要不要固定時間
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

    /// 開啟 SwiftData 資料庫並注入；帶 UI 測試啟動參數時改用測試準備的資料庫。每個行程只能呼叫一次
    ///
    /// - Returns: 這次啟動使用的資料庫
    @MainActor
    static func preparePersistence() -> LaunchPersistence {
#if DEBUG
        if let container = BLUITestHarness.prepareDatabaseIfNeeded() {
            return LaunchPersistence(uiTestContainer: container)
        }
#endif

        let persistence = LaunchPersistence(bootstrap: PersistenceContainer.makeBootstrap())
        prepareDependencies {
            $0.persistenceStatus = persistence.status
            // Preview 使用已載入範例資料的資料庫
            if !RuntimeEnvironment.isPreview {
                $0.buyLedgerDatabase = persistence.makeDatabase()
            }
        }
        return persistence
    }

    /// 建立資料遷移的服務與重做寫入的方式並注入；要在建立共用容器與開啟資料庫之後呼叫
    ///
    /// - Parameter persistence: 這次啟動使用的資料庫
    /// - Returns: 第一個畫面使用的關卡
    @MainActor
    static func prepareMigrationService(
        _ persistence: LaunchPersistence
    ) -> MigrationStatus.LaunchGate {
        @Dependency(\.buyLedgerDatabase) var database
        @Dependency(\.calendar) var calendar
        @Dependency(\.date) var date
        @Dependency(\.uuid) var uuid
        @Dependency(\.telemetryService) var telemetryService
        let environment = appSharedEnvironment()
        var assembly = MigrationAssembly(
            buildPrimaryStore: PrimaryLedgerStore.current,
            environment: environment,
            locations: migrationFileLocations,
            database: database,
            legacyStore: persistence.legacyStore,
            appVersion: Bundle.appVersion,
            calendar: calendar,
            now: { date.now },
            makeUUID: { uuid() },
            recordSummary: telemetryService.recordMigrationSummary
        )
#if DEBUG
        assembly.readAvailableCapacity = BLUITestHarness.availableCapacityReader(
            replacing: assembly.readAvailableCapacity
        )
#endif
        let runtime = assembly.makeRuntime()
        var service = runtime.service
#if DEBUG
        service = BLUITestHarness.applyMigrationPolicy(to: service)
#endif
        prepareDependencies {
            $0.sharedEnvironment = KotlinReference(environment)
            $0.ledgerMirroring = runtime.mirroring
            $0.migrationService = service
        }
#if DEBUG
        BLUITestHarness.prepareLedgerServicesIfNeeded(environment: environment)
#endif
        return runtime.initialGate
    }

    /// 初始化 Firebase 並強制開啟遙測，不讀取任何使用者偏好；資料庫開不起來時另外回報給崩潰診斷
    ///
    /// - Parameter crashDiagnosticsClient: 崩潰診斷服務；預設使用正式服務
    /// - Note: 單元測試與 UI 測試模式下直接略過
    static func configure(crashDiagnosticsClient: CrashDiagnosticsClient = .live) {
        guard !RuntimeEnvironment.isUnitTesting else {
            return
        }

#if DEBUG
        guard !BLUITestConfiguration.current.isEnabled else {
            return
        }
#endif

        @Dependency(\.telemetryService) var telemetryService
        telemetryService.enablePreInitializationCollection()

        FirebaseApp.configure()
        telemetryService.enableCollection()

        @Dependency(\.persistenceStatus) var persistenceStatus
        if case .degraded(let reason) = persistenceStatus {
            crashDiagnosticsClient.record("SwiftData store could not open: \(reason)")
        }
    }
}
