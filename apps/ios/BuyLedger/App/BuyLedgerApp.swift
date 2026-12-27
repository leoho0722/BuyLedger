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

    // MARK: - Init

    /// 建立所有視窗共用的物件；單元測試執行時略過整個啟動流程
    init() {
        if RuntimeEnvironment.isUnitTesting {
            coordinatorDependencies = nil
            ledgerBackgroundTime = nil
            fixedTimeZone = nil
            return
        }

        // 順序不可調換：UI 測試清除舊資料與寫入設定早於共用容器，容器建立時就會讀取偏好；
        // 共用容器早於資料庫；資料庫早於資料遷移，資料遷移早於建立共用的物件，它們都要用到前一步的結果
        let platform = AppLaunchConfigurator.makePlatform()
        fixedTimeZone = platform.fixedTimeZone
        let currencyMetadata = DeferredCurrencyMetadata()
        let configurationSignal = LaunchConfigurationSignal()
        let foregroundSignal = AppForegroundSignal()
        AppLaunchConfigurator.prepareUITestEnvironmentIfNeeded(platform: platform)
        AppLaunchConfigurator.startSharedContainer(
            configuration: AppLaunchConfigurator.makeSharedConfiguration(for: platform),
            bindings: PlatformBindingsAssembly(
                platform: platform,
                currencyMetadata: currencyMetadata,
                foregroundSignal: foregroundSignal
            ).makeBindings()
        )
        let persistence = AppLaunchConfigurator.preparePersistence()
        let ledger = AppLaunchConfigurator.prepareMigrationService(
            persistence,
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

        coordinatorDependencies = AppLaunchConfigurator.makeCoordinatorDependencies(
            platform: platform,
            persistence: persistence,
            ledger: ledger,
            notifyForeground: foregroundSignal.send
        )

        appDelegate.configureLaunch = {
            AppLaunchConfigurator.configure(
                mode: .current,
                firebaseSetupClient: platform.firebaseSetupClient,
                telemetryService: platform.telemetryService,
                crashDiagnosticsClient: platform.crashDiagnosticsClient,
                persistenceStatus: persistence.status,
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
