//
//  AppSession.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedPresentation
import Observation

/// 行程層級的啟動、App 鎖定、介面語言與寫入失敗通知，由 App 進入點建立一次，所有視窗共用
///
/// 資料能不能使用改變時直接通知每個視窗，不等畫面更新，畫面換掉之前 Store 就已經關閉
@MainActor
@Observable
final class AppSession {

    // MARK: - Properties

    /// 持有共用 Store 的 handle，直到 App 結束
    private let handle: AppSessionStoreFactory.Handle

    /// 通知共用模組 App 回到前景
    private let notifyForeground: () -> Void

    /// 持續把共用 Store 的狀態對映成畫面的值
    private let stateObservation: Task<Void, Never>

    /// 每個視窗收到資料能不能使用改變時要做的事
    @ObservationIgnored
    private var dataAvailabilityHandlers: [ObjectIdentifier: @MainActor () -> Void] = [:]

    // MARK: - Init

    /// 建立共用 Store 並開始啟動準備，接著送出目前的場景階段
    ///
    /// - Parameters:
    ///   - storeFactory: 建立共用 Store 的工廠
    ///   - scenePhase: 目前的場景階段
    ///   - notifyForeground: 通知共用模組 App 回到前景
    init(
        storeFactory: AppSessionStoreFactory,
        scenePhase: AppScenePhase,
        notifyForeground: @escaping () -> Void
    ) {
        let handle = storeFactory.make()
        let host = handle.host
        self.handle = handle
        self.notifyForeground = notifyForeground
        stateObservation = Task {
            await host.observe {}
        }
        host.onViewStateChange = { [weak self] previous in
            self?.notifyIfDataAvailabilityChanged(from: previous)
        }
        send(AppSessionIntent.ScenePhaseChanged(phase: scenePhase.sharedScenePhase))
    }

    /// 停止訂閱
    deinit {
        stateObservation.cancel()
    }
}

// MARK: - Nested Types

extension AppSession {

    /// 共用 Store 收到的意圖
    typealias AppSessionIntent = SharedPresentation.session.AppSessionIntent
}

// MARK: - Computed Properties

extension AppSession {

    /// 目前的啟動階段、鎖定狀態、介面語言與寫入失敗通知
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

    /// 場景階段改變：進入背景時鎖定，回到前景時解鎖並通知共用模組
    ///
    /// - Parameter scenePhase: 新的場景階段
    func changeScenePhase(to scenePhase: AppScenePhase) {
        send(AppSessionIntent.ScenePhaseChanged(phase: scenePhase.sharedScenePhase))
        if scenePhase == .active {
            notifyForeground()
        }
    }

    /// 登記一個視窗，資料變成可以或不能使用時立刻通知它
    ///
    /// - Parameters:
    ///   - window: 視窗的識別碼
    ///   - handler: 改變之後呼叫，`viewState` 已是新值
    func addWindow(
        _ window: ObjectIdentifier,
        onDataAvailabilityChange handler: @escaping @MainActor () -> Void
    ) {
        dataAvailabilityHandlers[window] = handler
    }

    /// 視窗已經關閉，不再通知它
    ///
    /// - Parameter window: 登記時使用的識別碼
    func removeWindow(_ window: ObjectIdentifier) {
        dataAvailabilityHandlers[window] = nil
    }
}

// MARK: - Private Method

private extension AppSession {

    /// 資料從可以使用變成不能使用，或反過來時，通知每個視窗
    ///
    /// - Parameter previous: 改變之前的值
    func notifyIfDataAvailabilityChanged(from previous: AppSessionViewState) {
        guard previous.isDataAvailable != viewState.isDataAvailable else {
            return
        }
        for handler in dataAvailabilityHandlers.values {
            handler()
        }
    }
}
