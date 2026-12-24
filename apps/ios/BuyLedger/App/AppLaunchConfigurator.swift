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
import SwiftData

/// 集中管理 App 啟動時的各項服務初始化
enum AppLaunchConfigurator {}

// MARK: - Computed Properties

extension AppLaunchConfigurator {

    /// 啟動時使用的持久層狀態；UI 測試已備妥測試資料庫時一律視為正常
    @MainActor
    static var activePersistenceStatus: PersistenceContainer.Status {
#if DEBUG
        if BLUITestHarness.modelContainer != nil {
            return .healthy
        }
#endif

        return PersistenceContainer.bootstrap.status
    }

    /// 匯入時讀取的 SwiftData 資料庫，沒有正常開啟或找不到檔案時為 `nil`
    @MainActor
    static var legacyStoreSource: LegacyStoreSource? {
#if DEBUG
        if let container = BLUITestHarness.modelContainer {
            return storeURL(of: container).map { .file($0) } ?? .inMemory
        }
#endif

        guard PersistenceContainer.bootstrap.status == .healthy else {
            return nil
        }
        return storeURL(of: PersistenceContainer.bootstrap.container).map { .file($0) }
    }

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

    /// 建立共用 Kotlin 程式碼的全域容器，之後才能取用共用物件；每個行程只能呼叫一次
    ///
    /// - Parameter configuration: 資料庫與照片的位置，以及要不要固定時間
    /// - Returns: 是否由這次呼叫建立
    @discardableResult
    static func startSharedContainer(configuration: SharedConfiguration) -> SharedStartResult {
        let result = initKoin(configuration: configuration)
        assert(result == .STARTED, "共用容器已經建立過")
        return result
    }

    /// 帶 UI 測試啟動參數時完成資料與依賴的前置注入
    @MainActor
    static func prepareUITestHarnessIfNeeded() {
#if DEBUG
        BLUITestHarness.prepareIfNeeded()
#endif
    }

    /// 建立資料遷移的服務與重做寫入的方式並注入；要在建立共用容器與準備 UI 測試之後呼叫
    ///
    /// - Returns: 第一個畫面使用的關卡
    @MainActor
    static func prepareMigrationService() -> MigrationStatus.LaunchGate {
        @Dependency(\.buyLedgerDatabase) var database
        @Dependency(\.calendar) var calendar
        @Dependency(\.date) var date
        @Dependency(\.uuid) var uuid
        @Dependency(\.telemetryService) var telemetryService
        let assembly = MigrationAssembly(
            environment: appSharedEnvironment(),
            locations: migrationFileLocations,
            database: database,
            legacyStore: legacyStoreSource,
            appVersion: Bundle.appVersion,
            calendar: calendar,
            now: { date.now },
            makeUUID: { uuid() },
            monthlyFormulaProbe: DashboardFormulaProbe(monthlyGoal: 0).probe,
            recordSummary: telemetryService.recordMigrationSummary
        )
        let runtime = assembly.makeRuntime()
        var service = runtime.service
#if DEBUG
        service = BLUITestHarness.applyMigrationPolicy(to: service)
#endif
        prepareDependencies {
            $0.ledgerMirroring = runtime.mirroring
            $0.migrationService = service
        }
#if DEBUG
        BLUITestHarness.prepareLedgerServicesIfNeeded()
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

        if case .degraded(let reason) = PersistenceContainer.bootstrap.status {
            crashDiagnosticsClient.record("SwiftData store could not open: \(reason)")
        }
    }
}

// MARK: - Private Method

private extension AppLaunchConfigurator {

    /// 取得資料庫檔案的位置
    ///
    /// - Parameter container: SwiftData 的容器
    /// - Returns: 資料庫檔案，資料只在記憶體時為 `nil`
    static func storeURL(of container: ModelContainer) -> URL? {
        container.configurations.first { !$0.isStoredInMemoryOnly }?.url
    }
}
