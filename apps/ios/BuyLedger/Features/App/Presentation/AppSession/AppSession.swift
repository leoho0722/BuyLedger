//
//  AppSession.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedPresentation
import Foundation
import Observation

/// 行程層級的啟動、App 鎖定與寫入失敗通知，由 App 進入點建立一次，所有視窗共用
///
/// 主內容第一次可以出現時，要求匯入、比對與更新幣別清單，每次啟動只有一次
@MainActor
@Observable
final class AppSession {

    // MARK: - Properties

    /// 持有共用 Store 的 handle，直到 App 結束
    private let handle: AppSessionStoreFactory.Handle

    /// 資料遷移的操作
    private let migrationService: MigrationService

    /// 通知共用模組 App 回到前景
    private let notifyForeground: () -> Void

    /// 取得目前時間，資料遷移狀態頁計算天數時使用
    private let now: @Sendable () -> Date

    /// 持續把共用 Store 的狀態對映成畫面的值
    private let stateObservation: Task<Void, Never>

    /// 等主內容可以出現之後執行一次的工作
    private let startupWork: Task<Void, Never>

    // MARK: - Init

    /// 建立共用 Store 並開始啟動準備，接著送出目前的場景階段
    ///
    /// - Parameters:
    ///   - storeFactory: 建立共用 Store 的工廠
    ///   - scenePhase: 目前的場景階段
    ///   - migrationService: 資料遷移的操作
    ///   - currencyMetadataService: 更新支援幣別清單的操作
    ///   - notifyForeground: 通知共用模組 App 回到前景
    ///   - now: 取得目前時間
    init(
        storeFactory: AppSessionStoreFactory,
        scenePhase: AppScenePhase,
        migrationService: MigrationService,
        currencyMetadataService: CurrencyMetadataService,
        notifyForeground: @escaping () -> Void,
        now: @escaping @Sendable () -> Date
    ) {
        let handle = storeFactory.make()
        let host = handle.host
        self.handle = handle
        self.migrationService = migrationService
        self.notifyForeground = notifyForeground
        self.now = now
        stateObservation = Task {
            await host.observe {}
        }
        startupWork = Task {
            let readiness = Observations { @MainActor in
                host.viewState.phase == .ready
            }
            for await isReady in readiness where isReady {
                migrationService.send(.importLegacyStore)
                // 每次用完就關掉 App 時不會有回到前景的時機，所以啟動後固定要求一次
                migrationService.send(.compareStoresDaily)
                _ = try? await currencyMetadataService.refreshIfStale(604_800) // 失敗時沿用快取
                return
            }
        }
        send(AppSessionIntent.ScenePhaseChanged(phase: scenePhase.sharedScenePhase))
    }

    /// 停止訂閱與還沒開始的工作
    deinit {
        stateObservation.cancel()
        startupWork.cancel()
    }
}

// MARK: - Nested Types

extension AppSession {

    /// 共用 Store 收到的意圖
    typealias AppSessionIntent = SharedPresentation.session.AppSessionIntent
}

// MARK: - Computed Properties

extension AppSession {

    /// 目前的啟動階段、鎖定狀態與寫入失敗通知
    var viewState: AppSessionViewState {
        handle.host.viewState
    }
}

// MARK: - Internal Method

extension AppSession {

    /// 送出意圖，返回前 `viewState` 已是新值
    ///
    /// - Parameter intent: 要送出的意圖
    func send(_ intent: any AppSessionIntent) {
        handle.host.send(intent)
    }

    /// 場景階段改變：進入背景時鎖定，回到前景時解鎖並通知共用模組，主內容可以出現時再要求每日比對
    ///
    /// - Parameter scenePhase: 新的場景階段
    func changeScenePhase(to scenePhase: AppScenePhase) {
        send(AppSessionIntent.ScenePhaseChanged(phase: scenePhase.sharedScenePhase))
        guard scenePhase == .active else {
            return
        }

        notifyForeground()
        guard viewState.phase == .ready else {
            // 主內容出現之後的第一次比對由啟動時的工作要求
            return
        }
        migrationService.send(.compareStoresDaily)
    }

    /// 建立資料遷移狀態頁的模型，每次打開各用一個
    ///
    /// - Parameter blockReason: 從阻擋畫面打開時的阻擋原因，由設定頁打開時為 `nil`
    /// - Returns: 還沒開始接收狀態的模型
    func makeMigrationStatusModel(
        blockReason: LaunchBlockReason? = nil
    ) -> MigrationStatusModel {
        MigrationStatusModel(
            viewState: MigrationStatusViewState(openedFrom: blockReason),
            migrationService: migrationService,
            now: now
        )
    }
}
