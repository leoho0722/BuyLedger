//
//  MockAppSessionStoreFactory.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedPresentation
import Foundation

@testable import BuyLedger

/// App 層級 Store 工廠的替身，顯示測試指定的內容，並記下收到的意圖與建立次數
///
/// 持有 handle 讓 `isolated deinit` 不會發生，關閉次數只反映明確的關閉
@MainActor
final class MockAppSessionStoreFactory {

    // MARK: - Properties

    /// 依建立順序的 handle；一次啟動只應該有一個
    private(set) var handles: [AppSessionStoreFactory.Handle] = []

    /// 關閉的次數，所有 handle 合計
    private(set) var closeCount = 0

    /// 依收到順序的意圖
    private(set) var intents: [Intent] = []

    /// 目前顯示的內容，所有 handle 共用
    private var viewState: AppSessionViewState

    /// 代表目前狀態的物件；宿主以物件辨認狀態有沒有改變，每次改變都換新
    private var state = NSObject()

    /// 訂閱中的狀態通知，依訂閱編號
    private var observers: [Int: @MainActor () -> Void] = [:]

    /// 下一個訂閱的編號
    private var nextObserverID = 0

    // MARK: - Init

    /// 建立顯示指定內容的替身
    ///
    /// - Parameter viewState: 一開始顯示的內容，預設主內容可以出現
    init(viewState: AppSessionViewState = .sample) {
        self.viewState = viewState
    }
}

// MARK: - Nested Types

extension MockAppSessionStoreFactory {

    /// 收到的意圖，可以直接比較
    enum Intent: Equatable, Sendable {

        /// 場景階段改變
        ///
        /// - Parameter phase: 新的場景階段
        case scenePhaseChanged(AppScenePhase)

        /// 要求解鎖
        case unlockRequested

        /// 選了一個處置
        ///
        /// - Parameter code: 處置代碼
        case resolutionSelected(code: String)

        /// 同意執行處置
        case resolutionConfirmed

        /// 關閉確認視窗
        case confirmationCancelled

        /// 打開資料遷移狀態頁
        case migrationStatusRequested

        /// 關閉資料遷移狀態頁
        case migrationStatusClosed

        /// 看過寫入沒有儲存的通知
        ///
        /// - Parameter shownCount: 顯示通知時的失敗總數
        case lateFailureNoticeDismissed(shownCount: Int64)

        /// 選好要不要收集紀錄
        ///
        /// - Parameter isAllowed: 同意時為 `true`
        case telemetryConsentChosen(isAllowed: Bool)

        /// 這個替身不認得的意圖
        case unknown
    }
}

// MARK: - Init

extension MockAppSessionStoreFactory.Intent {

    /// 由共用模組的意圖轉換
    ///
    /// - Parameter intent: 共用模組的意圖
    init(_ intent: any SharedPresentation.session.AppSessionIntent) {
        switch intent.sealedType() {
        case .scenePhaseChanged(let changed):
            self = .scenePhaseChanged(AppScenePhase(changed.value.phase))

        case .unlockRequested:
            self = .unlockRequested

        case .resolutionSelected(let selected):
            self = .resolutionSelected(code: selected.value.code)

        case .resolutionConfirmed:
            self = .resolutionConfirmed

        case .confirmationCancelled:
            self = .confirmationCancelled

        case .migrationStatusRequested:
            self = .migrationStatusRequested

        case .migrationStatusClosed:
            self = .migrationStatusClosed

        case .lateFailureNoticeDismissed(let dismissed):
            self = .lateFailureNoticeDismissed(shownCount: dismissed.value.shownCount)

        case .telemetryConsentChosen(let chosen):
            self = .telemetryConsentChosen(isAllowed: chosen.value.isAllowed)

        case .unknown:
            self = .unknown
        }
    }
}

private extension AppScenePhase {

    /// 由共用模組的場景階段轉換
    ///
    /// - Parameter phase: 共用模組的場景階段
    init(_ phase: SharedPresentation.session.SessionScenePhase) {
        switch phase {
        case .ACTIVE:
            self = .active

        case .INACTIVE:
            self = .inactive

        case .BACKGROUND:
            self = .background
        }
    }
}

// MARK: - Computed Properties

extension MockAppSessionStoreFactory {

    /// 以這個替身建立 handle 的工廠
    var factory: AppSessionStoreFactory {
        AppSessionStoreFactory(
            make: { self.makeHandle() }
        )
    }
}

// MARK: - Internal Method

extension MockAppSessionStoreFactory {

    /// 改變顯示的內容並通知訂閱者，和共用 Store 自己改變狀態時相同
    ///
    /// - Parameter change: 要做的改變
    func update(_ change: (inout AppSessionViewState) -> Void) {
        change(&viewState)
        state = NSObject()
        for onChange in observers.values {
            onChange()
        }
    }

    /// 建立顯示目前內容的 handle，收到的意圖只記下來
    ///
    /// - Returns: 新的 handle
    func makeHandle() -> AppSessionStoreFactory.Handle {
        let handle = SharedStoreHandle(
            source: AppSessionStoreFactory.Source(
                currentState: { [weak self] in self?.state ?? NSObject() },
                makeViewState: { [weak self] _ in self?.viewState ?? .sample },
                send: { [weak self] in self?.intents.append(Intent($0)) },
                takeOutputs: { [] },
                observeState: { [weak self] in await self?.observe($0) },
                observeOutputs: { _ in },
                close: { [weak self] in self?.closeCount += 1 }
            )
        )
        handles.append(handle)
        return handle
    }
}

// MARK: - Private Method

private extension MockAppSessionStoreFactory {

    /// 保留通知直到呼叫的工作被取消
    ///
    /// - Parameter onChange: 狀態改變時呼叫
    func observe(_ onChange: @escaping @MainActor () -> Void) async {
        let id = nextObserverID
        nextObserverID += 1
        observers[id] = onChange
        // 訂閱之前可能已經改變，和共用 Store 的狀態串流一樣先通知一次
        onChange()
        let untilCancelled = Signal()
        await untilCancelled.wait()
        observers[id] = nil
    }
}
