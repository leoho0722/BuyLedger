//
//  BuyLedgerApp.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/4/29.
//

import BuyLedgerShared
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

    /// 進入背景時做完寫入與資料遷移的工作；單元測試執行時不建立，為 `nil`
    private let ledgerBackgroundTime: LedgerBackgroundTime?

    #if DEBUG

    /// 啟動參數要求時取代主內容的合成訂單清單，否則為 `nil`
    private let syntheticOrderList: SyntheticOrderListHandle?

    #endif

    // MARK: - Init

    /// 建立 App 根狀態；單元測試執行時略過整個啟動流程
    init() {
        if RuntimeEnvironment.isUnitTesting {
            store = nil
            ledgerBackgroundTime = nil
            #if DEBUG
            syntheticOrderList = nil
            #endif
            return
        }

        // 順序不可調換：共用容器早於資料庫，它的設定只從啟動參數算出，不必等 UI 測試的準備；
        // 資料庫與 UI 測試的依賴早於資料遷移與 store 建立，否則依賴已定型
        AppLaunchConfigurator.startSharedContainer(
            configuration: AppLaunchConfigurator.sharedConfiguration
        )
        let persistence = AppLaunchConfigurator.preparePersistence()
        let launchGate = AppLaunchConfigurator.prepareMigrationService(persistence)

        @Dependency(\.settingsService) var settingsService
        @Dependency(\.migrationService) var migrationService
        @Dependency(\.sharedEnvironment) var injectedEnvironment
        guard let environment = injectedEnvironment else {
            fatalError("sharedEnvironment must be injected before LedgerBackgroundTime is created.")
        }
        let preferences = settingsService.load()
        ledgerBackgroundTime = LedgerBackgroundTime(
            waitForCommits: {
                try? await environment.object.waitForCommits()  // 只在取消時拋出，取消後不用再等
            },
            waitUntilIdle: migrationService.waitUntilIdle
        )

        store = Store(
            initialState: RootFeature.State(
                launchGate: launchGate,
                preferences: preferences,
                appVersion: Bundle.appVersion
            )
        ) {
            RootFeature()
        }

        #if DEBUG
        syntheticOrderList = SyntheticOrderListLaunch(configuration: .current)
            .makeHandle(environment: environment.object)
        #endif
    }

    // MARK: - Body

    /// App 的視窗：顯示根畫面，把前景與背景切換轉給 `AppLockFeature`，進入背景時做完寫入與資料遷移的工作
    var body: some Scene {
        WindowGroup {
            #if DEBUG
            if let syntheticOrderList {
                SyntheticOrderListScreen(handle: syntheticOrderList)
            } else {
                rootContent
            }
            #else
            rootContent
            #endif
        }
        .onChange(of: scenePhase, initial: true) { _, newPhase in
            guard let store else {
                return
            }

            store.scope(\.appLock, action: \.appLock)
                .send(.view(.scenePhaseChanged(AppScenePhase(newPhase))))
            if newPhase == .background {
                ledgerBackgroundTime?.request()
            }
        }
    }
}

// MARK: - Private Views

private extension BuyLedgerApp {

    /// 正常啟動的根畫面；單元測試執行時沒有內容
    @ViewBuilder
    var rootContent: some View {
        if let store {
            RootView(store: store)
        }
    }
}
