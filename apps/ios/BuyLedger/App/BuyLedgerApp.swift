//
//  BuyLedgerApp.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/4/29.
//

import ComposableArchitecture
import SwiftUI

/// BuyLedger 的 App 入口
@main
struct BuyLedgerApp: App {

    // MARK: - Properties

    /// 目前 App 場景狀態，交給 `AppLockFeature` 處理
    @Environment(\.scenePhase) private var scenePhase

    /// `AppDelegate`，負責 App 啟動設定
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    /// App 根層級的 `Store`；單元測試執行時不建立，為 `nil`
    private let store: StoreOf<RootFeature>?

    /// 進入背景時做完資料遷移的工作；單元測試執行時不建立，為 `nil`
    private let migrationBackgroundTime: MigrationBackgroundTime?

    // MARK: - Init

    /// 建立 App 根狀態；單元測試執行時略過整個啟動流程
    init() {
        if RuntimeEnvironment.isUnitTesting {
            store = nil
            migrationBackgroundTime = nil
            return
        }

        // 順序不可調換：共用容器早於資料庫，它的設定只從啟動參數算出，不必等 UI 測試的準備；
        // UI 測試的依賴注入早於資料遷移與 store 建立，否則依賴已定型
        AppLaunchConfigurator.startSharedContainer(
            configuration: AppLaunchConfigurator.sharedConfiguration
        )
        AppLaunchConfigurator.prepareUITestHarnessIfNeeded()
        let launchGate = AppLaunchConfigurator.prepareMigrationService()
        let persistenceStatus = AppLaunchConfigurator.activePersistenceStatus

        @Dependency(\.settingsService) var settingsService
        @Dependency(\.migrationService) var migrationService
        let preferences = settingsService.load()
        migrationBackgroundTime = MigrationBackgroundTime(
            waitUntilIdle: migrationService.waitUntilIdle
        )

        store = Store(
            initialState: RootFeature.State(
                persistenceStatus: persistenceStatus,
                launchGate: launchGate,
                preferences: preferences,
                appVersion: Bundle.appVersion
            )
        ) {
            RootFeature()
        }
    }

    // MARK: - Body

    /// App 的視窗：顯示根畫面，把前景與背景切換轉給 `AppLockFeature`，進入背景時做完資料遷移的工作
    var body: some Scene {
        WindowGroup {
            if let store {
                RootView(store: store)
            }
        }
        .onChange(of: scenePhase, initial: true) { _, newPhase in
            guard let store else {
                return
            }

            store.scope(\.appLock, action: \.appLock)
                .send(.view(.scenePhaseChanged(AppScenePhase(newPhase))))
            if newPhase == .background {
                migrationBackgroundTime?.request()
            }
        }
    }
}
