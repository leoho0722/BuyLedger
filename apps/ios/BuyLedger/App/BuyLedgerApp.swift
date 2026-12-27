//
//  BuyLedgerApp.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/4/29.
//

import BuyLedgerShared
import SwiftUI

/// BuyLedger 的 App 入口
@main
struct BuyLedgerApp: App {

    // MARK: - Properties

    /// 所有視窗合起來的場景階段，交給 `AppSession` 處理
    @Environment(\.scenePhase) private var scenePhase

    /// `AppDelegate`，負責 App 啟動設定
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    /// 所有視窗共用的物件，啟動階段與 App 鎖定只有這一份；單元測試執行時不建立，為 `nil`
    private let coordinatorDependencies: AppCoordinator.Dependencies?

    /// 進入背景時做完寫入與資料遷移的工作；單元測試執行時不建立，為 `nil`
    private let ledgerBackgroundTime: LedgerBackgroundTime?

    /// 畫面固定使用的時區；正式 App 為 `nil`，跟著裝置
    private let fixedTimeZone: TimeZone?

    /// 取代系統開啟網頁的方式；正式 App 為 `nil`，由系統開啟瀏覽器
    private let openWebPage: (@MainActor @Sendable (_ address: URL) -> Void)?

    // MARK: - Init

    /// 建立所有視窗共用的物件；單元測試執行時略過整個啟動流程
    init() {
        if RuntimeEnvironment.isUnitTesting {
            coordinatorDependencies = nil
            ledgerBackgroundTime = nil
            fixedTimeZone = nil
            openWebPage = nil
            return
        }

        // 順序不可調換：UI 測試清除舊資料與寫入設定早於共用容器，容器建立時就會讀取偏好；
        // 共用容器與 SwiftData 早於資料遷移，資料遷移早於建立共用的物件，它們都要用到前一步的結果；
        // 沒有同意時刪除留下的紀錄要在寫入測試設定之後盡早執行，避免紀錄先送出
        let platform = AppLaunchConfigurator.makePlatform()
        fixedTimeZone = platform.fixedTimeZone
        openWebPage = platform.openWebPage
        let currencyMetadata = DeferredCurrencyMetadata()
        let configurationSignal = LaunchConfigurationSignal()
        let foregroundSignal = AppForegroundSignal()
        AppLaunchConfigurator.prepareUITestEnvironmentIfNeeded(platform: platform)
        // 共用物件還沒建立，直接讀取保存的選擇
        AppLaunchConfigurator.discardRecordsWithoutConsent(
            mode: .current,
            telemetryConsent: platform.settingsService.load().telemetryConsent,
            telemetryService: platform.telemetryService
        )
        AppLaunchConfigurator.startSharedContainer(
            configuration: AppLaunchConfigurator.makeSharedConfiguration(for: platform),
            bindings: PlatformBindingsAssembly(
                platform: platform,
                currencyMetadata: currencyMetadata,
                foregroundSignal: foregroundSignal
            ).makeBindings()
        )
        let legacyStore = AppLaunchConfigurator.prepareLegacyStore(
            crashDiagnosticsClient: platform.crashDiagnosticsClient
        )
        let ledger = AppLaunchConfigurator.prepareMigrationService(
            legacyStore,
            platform: platform,
            currencyMetadata: currencyMetadata,
            configurationSignal: configurationSignal
        )

        ledgerBackgroundTime = LedgerBackgroundTime(
            waitForCommits: {
                try? await ledger.environment.object.waitForCommits()  // 只在取消時拋出，取消後不用再等
            },
            waitUntilIdle: ledger.migrationService.waitUntilIdle
        )

        let coordinatorDependencies = AppLaunchConfigurator.makeCoordinatorDependencies(
            platform: platform,
            legacyStore: legacyStore,
            ledger: ledger,
            notifyForeground: foregroundSignal.send
        )
        self.coordinatorDependencies = coordinatorDependencies

        appDelegate.configureLaunch = {
            AppLaunchConfigurator.configure(
                mode: .current,
                telemetryConsent: coordinatorDependencies.session.viewState.telemetryConsent,
                firebaseSetupClient: platform.firebaseSetupClient,
                telemetryService: platform.telemetryService,
                signal: configurationSignal
            )
        }
    }

    // MARK: - Body

    /// App 的視窗：顯示根畫面，把前景與背景切換轉給 `AppSession`，進入背景時做完寫入與資料遷移的工作
    var body: some Scene {
        WindowGroup {
            if let coordinatorDependencies {
                RootWindowView(dependencies: coordinatorDependencies)
                    .transformEnvironment(\.timeZone) { timeZone in
                        timeZone = fixedTimeZone ?? timeZone
                    }
                    .transformEnvironment(\.openURL) { action in
                        guard let openWebPage else {
                            return
                        }
                        action = OpenURLAction { address in
                            openWebPage(address)
                            return .handled
                        }
                    }
            }
        }
        .onChange(of: scenePhase, initial: true) { _, newPhase in
            guard let coordinatorDependencies else {
                return
            }

            coordinatorDependencies.session.changeScenePhase(to: AppScenePhase(newPhase))
            if newPhase == .background {
                ledgerBackgroundTime?.request()
            }
        }
    }
}
