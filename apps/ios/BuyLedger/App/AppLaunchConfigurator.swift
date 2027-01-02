//
//  AppLaunchConfigurator.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/5/25.
//

import BuyLedgerShared
import BuyLedgerSharedCapabilities
import Foundation
import OSLog

/// App 啟動時的組裝步驟，由 App 進入點依序呼叫；正式 App 與 UI 測試走相同的步驟，只有收到的 `AppPlatform` 不同
struct AppLaunchConfigurator {

    // MARK: - Properties

    /// 這次啟動使用的系統功能與系統值
    let platform: AppPlatform

    /// 這次啟動的執行方式
    let mode: LaunchMode
}

// MARK: - Init

extension AppLaunchConfigurator {

    /// 依執行環境建立，每個行程只能呼叫一次；寫在 extension 才能保留合成的 memberwise init
    ///
    /// 帶 UI 測試啟動參數時使用測試的替身，在 Preview 使用固定內容，其他情況使用正式的系統功能
    ///
    /// - Parameter environment: 目前的執行環境
    init(environment: RuntimeEnvironment) {
        let mode = LaunchMode(environment: environment)
#if DEBUG
        let configuration = BLUITestConfiguration()
        if configuration.isEnabled {
            self.init(platform: AppPlatform(configuration: configuration), mode: mode)
            return
        }
        if environment.isPreview {
            self.init(platform: .previewValue, mode: mode)
            return
        }
#endif

        self.init(platform: AppPlatform(), mode: mode)
    }
}

// MARK: - Internal Method

extension AppLaunchConfigurator {

    /// 帶 UI 測試啟動參數時清除上一次啟動的資料並寫入測試的設定；要在建立共用容器之前呼叫
    @MainActor
    func prepareUITestEnvironmentIfNeeded() {
#if DEBUG
        harness.prepareEnvironmentIfNeeded(settingsService: platform.settingsService)
#endif
    }

    /// 使用者沒有同意收集時，刪除先前的版本留在裝置上、還沒傳出的紀錄；要在啟動的最前面呼叫
    ///
    /// Firebase 的傳送佇列在 SDK 載入後不到一秒就會送出，等到 `configure` 才刪除就來不及
    ///
    /// - Parameter telemetryConsent: 保存的選擇；還沒選擇時也要刪除
    /// - Note: 單元測試與 UI 測試模式下直接略過
    func discardRecordsWithoutConsent(telemetryConsent: TelemetryConsent) {
        guard mode == .standard, !telemetryConsent.isAllowed else {
            return
        }

        platform.telemetryService.discardStoredRecords()
    }

    /// 產生建立共用容器的設定
    ///
    /// - Returns: 資料庫與照片的位置、要不要固定時間，以及能不能自行輸入 AI 摘要的模型
    func makeSharedConfiguration() -> SharedConfiguration {
#if DEBUG
        let allowsCustomAIModels = true
#else
        let allowsCustomAIModels = false
#endif
        let locations = platform.launchFileLocations
        return SharedConfiguration(
            databaseDirectory: locations.databaseDirectory.path,
            photosDirectory: locations.photosDirectory.path,
            clockEpochMillis: platform.fixedTime.map { EpochMilliseconds($0).value },
            allowsCustomAIModels: allowsCustomAIModels
        )
    }

    /// 建立共用 Kotlin 程式碼的全域容器，之後才能取用共用物件；每個行程只能呼叫一次
    ///
    /// - Parameter bindings: 交給共用模組的平台功能
    /// - Returns: 是否由這次呼叫建立
    @discardableResult
    func startSharedContainer(bindings: IosPlatformBindings) -> SharedStartResult {
        let result = initKoin(configuration: makeSharedConfiguration(), bindings: bindings)
        assert(result == .STARTED, "共用容器已經建立過")
        return result
    }

    /// 取得 App 的共用物件，並組成幣別主檔服務放進 `currencyMetadata`，平台功能之後才讀得到；要在建立共用容器之後呼叫
    ///
    /// - Parameter currencyMetadata: 平台功能取用幣別主檔服務的位置
    /// - Returns: App 的共用物件
    @MainActor
    func prepareSharedEnvironment(
        currencyMetadata: DeferredCurrencyMetadata
    ) -> KotlinReference<SharedEnvironment> {
        let environment = KotlinReference(appSharedEnvironment())
        currencyMetadata.provide(
            platform.makeCurrencyMetadataService(SharedCurrencyCache(environment: environment))
        )
#if DEBUG
        harness.injectLedgerFaultsIfNeeded(into: environment.object)
#endif
        return environment
    }

    /// 建立開啟帳本的啟動準備；啟動設定執行完才會開啟，帳本不能使用的紀錄才送得出去
    ///
    /// - Parameters:
    ///   - environment: App 的共用物件
    ///   - configurationSignal: 啟動設定執行完的訊號
    /// - Returns: 還沒有開始的啟動準備
    @MainActor
    func makeLaunchPreparer(
        environment: KotlinReference<SharedEnvironment>,
        configurationSignal: LaunchConfigurationSignal
    ) -> KotlinReference<LedgerLaunchPreparer> {
        let locations = platform.launchFileLocations
        let procedure = LedgerLaunchProcedure(
            ledger: KotlinReference(environment.object.launchLedger()),
            recordStore: LaunchRecordStore(fileURL: locations.recordFile),
            legacyFiles: LegacyStoreFiles(rootDirectory: locations.rootDirectory),
            movedAsideDirectory: locations.movedAsideDirectory,
            now: platform.now,
            reportFailure: { [record = platform.crashDiagnosticsClient.record] message in
                AppLogger.persistence.fault("\(message, privacy: .public)")
                record(message)
            }
        )
#if DEBUG
        let harness = self.harness
        return KotlinReference(
            LedgerLaunchPreparer(procedure: procedure) {
                await configurationSignal.wait()
                await harness.seedLedgerIfNeeded(in: environment)
            }
        )
#else
        return KotlinReference(
            LedgerLaunchPreparer(procedure: procedure) {
                await configurationSignal.wait()
            }
        )
#endif
    }

    /// 建立所有視窗共用的物件並要求啟動準備，每個行程只能呼叫一次
    ///
    /// - Parameters:
    ///   - environment: App 的共用物件
    ///   - preparer: 開啟帳本的啟動準備
    ///   - notifyForeground: 通知共用模組 App 回到前景
    /// - Returns: 交給每個視窗的 `AppCoordinator` 使用的物件
    /// - Note: 這時還讀不到場景階段；非使用中不會鎖定也不會要求驗證，第一個畫面出現時才換成實際的階段
    @MainActor
    func makeCoordinatorDependencies(
        environment: KotlinReference<SharedEnvironment>,
        preparer: any SharedCapabilities.AppLaunchPreparer,
        notifyForeground: @escaping () -> Void
    ) -> AppCoordinator.Dependencies {
        AppCoordinator.Dependencies(
            session: AppSession(
                storeFactory: AppSessionStoreFactory(environment: environment, preparer: preparer),
                scenePhase: .inactive,
                notifyForeground: notifyForeground
            ),
            factories: AppStoreFactories(environment: environment),
            activeWindowTracker: ActiveWindowTracker(),
            photoService: makePhotoService(environment: environment.object),
            photoLoader: OrderPhotoLoader(
                photosDirectory: platform.launchFileLocations.photosDirectory
            ),
            appVersion: platform.appVersion,
            clock: platform.clock
        )
    }

    /// 初始化 Firebase，並依使用者的選擇開關遙測；App Check 不受這個選擇影響
    ///
    /// - Parameters:
    ///   - telemetryConsent: 使用者是否同意收集使用情形、當機與執行速度的紀錄；還沒選擇時不收集
    ///   - signal: 返回前一定會送出的訊號，啟動準備等到它才開啟帳本
    /// - Note: 單元測試與 UI 測試模式下直接略過，只送出訊號
    func configure(telemetryConsent: TelemetryConsent, signal: LaunchConfigurationSignal) {
        defer {
            // 略過的路徑也要送出，否則主內容一直不會出現
            signal.complete()
        }

        guard mode == .standard else {
            return
        }

        // 順序不可調換：遙測的初始狀態與 App Check 的提供者都要在初始化 Firebase 之前設定
        platform.telemetryService.prepareCollection(telemetryConsent.isAllowed)
        platform.firebaseSetupClient.installAppCheckProvider()
        platform.firebaseSetupClient.configureApp()
        platform.telemetryService.setCollectionAllowed(telemetryConsent.isAllowed)
    }
}

// MARK: - Private Method

private extension AppLaunchConfigurator {

#if DEBUG
    /// 依啟動參數做 UI 測試的準備；沒有帶參數時每一步都不做事
    @MainActor
    var harness: BLUITestHarness {
        BLUITestHarness(configuration: BLUITestConfiguration())
    }
#endif

    /// 建立匯入照片與刪除暫存檔的操作；帶 UI 測試啟動參數時改用不讀系統照片的替身
    ///
    /// - Parameter environment: App 的共用物件
    /// - Returns: 所有視窗共用的照片操作
    @MainActor
    func makePhotoService(environment: SharedEnvironment) -> PhotoService {
        let writer = StagedPhotoWriter(environment: environment, makeUUID: platform.makeUUID)
        let service = PhotoService(writer: writer)
#if DEBUG
        return harness.photoService(replacing: service, writer: writer)
#else
        return service
#endif
    }
}
