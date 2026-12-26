//
//  LaunchBlockFeature.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/24.
//

import ComposableArchitecture
import Foundation

/// 資料遷移不能讓主內容出現時的阻擋畫面：說明原因，並把使用者選的動作交給啟動載入功能
@Reducer
struct LaunchBlockFeature {

    // MARK: - State

    /// 阻擋畫面的狀態
    @ObservableState
    struct State: Equatable {

        /// 畫面顯示的內容
        let block: LaunchBlock

        /// 上一次選的動作是否因為沒有通過驗證而沒有執行，下一次選擇動作或解鎖成功時清除
        var hasFailedUnlock = false

        /// 執行動作之前的確認 alert，或資料遷移狀態頁
        @Presents var destination: Destination.State?
    }

    // MARK: - Action

    /// 阻擋畫面可處理的事件
    enum Action {

        /// 阻擋畫面送出的使用者操作
        ///
        /// - Parameter action: 選擇的操作
        case view(View)

        /// 交給啟動載入功能處理的結果
        ///
        /// - Parameter delegate: 需要上層處理的事件
        case delegate(Delegate)

        /// 啟動載入功能在解鎖之後送出，打開資料遷移狀態頁
        case migrationStatusUnlocked

        /// 確認 alert 與狀態頁的呈現事件
        ///
        /// - Parameter action: alert 被關閉、使用者確認或狀態頁的事件
        case destination(PresentationAction<Destination.Action>)

        /// 使用者在阻擋畫面上的操作
        @CasePathable
        enum View: Equatable {

            /// 使用者點擊一個動作
            ///
            /// - Parameter resolution: 選擇的動作
            case resolutionTapped(LaunchResolution)

            /// 使用者要查看資料遷移狀態頁
            case migrationStatusButtonTapped

            /// 使用者關閉資料遷移狀態頁
            case migrationStatusCloseButtonTapped

            /// App 進入背景
            case sceneEnteredBackground
        }

        /// 需要上層處理的事件
        @CasePathable
        enum Delegate: Equatable {

            /// 使用者決定執行一個動作，需要確認的已經確認過
            ///
            /// - Parameters:
            ///   - resolution: 選擇的動作
            ///   - reason: 做選擇時畫面顯示的原因
            case resolutionRequested(LaunchResolution, reason: LaunchBlockReason)

            /// 使用者要查看資料遷移狀態頁，啟用 App 鎖定時要先解鎖
            case migrationStatusUnlockRequested
        }
    }

    // MARK: - Body

    /// 組合動作邏輯與呈現的目的地，具體事件由 `core(state:action:)` 處理
    var body: some ReducerOf<Self> {
        Reduce(core)
            .ifLet(\.$destination, action: \.destination)
    }
}

// MARK: - Nested Types

extension LaunchBlockFeature {

    /// 阻擋畫面可呈現的確認視窗與狀態頁，同一時間只有一個
    @Reducer
    enum Destination {

        /// 執行動作之前顯示的 alert
        ///
        /// - Parameter state: 確認視窗的標題、訊息與按鈕
        @ReducerCaseIgnored case alert(AlertState<Alert>)

        /// 資料遷移狀態頁
        ///
        /// - Parameter feature: 顯示遷移狀態的 Feature
        case migrationStatus(MigrationStatusFeature)

        /// 確認視窗與狀態頁送回的事件
        @CasePathable
        enum Action {

            /// alert 被關閉或選擇確認
            ///
            /// - Parameter action: 使用者選取的確認選項
            case alert(Alert)

            /// 狀態頁事件
            ///
            /// - Parameter action: 讀出內容與要求重新檢查的事件
            case migrationStatus(MigrationStatusFeature.Action)
        }

        /// 確認 alert 的選項
        @CasePathable
        enum Alert: Equatable {

            /// 使用者確認執行這個動作
            ///
            /// - Parameter resolution: 要執行的動作
            case confirm(LaunchResolution)
        }
    }
}

// MARK: - Internal Method

extension LaunchBlockFeature.Destination.State {

    /// 建立執行動作之前的確認 alert，說明哪些資料可能不會出現
    ///
    /// - Parameters:
    ///   - resolution: 要執行的動作
    ///   - reason: 不能顯示主內容的原因
    /// - Returns: 包含標題、訊息與按鈕的 Destination state
    static func confirmation(
        of resolution: LaunchResolution,
        for reason: LaunchBlockReason
    ) -> Self {
        .alert(
            AlertState {
                TextState(reason.title(of: resolution))
            } actions: {
                ButtonState(role: .destructive, action: .confirm(resolution)) {
                    TextState(reason.confirmationButtonTitle)
                }
                ButtonState(role: .cancel) {
                    TextState("common.action.cancel")
                }
            } message: {
                TextState(reason.confirmationMessage)
            }
        )
    }
}

// MARK: - Equatable

extension LaunchBlockFeature.Destination.State: Equatable {}

// MARK: - Private Method

private extension LaunchBlockFeature {

    /// 依使用者的操作顯示確認視窗或狀態頁，或把決定的動作交給上層
    ///
    /// - Parameters:
    ///   - state: 目前的阻擋畫面狀態，直接就地修改
    ///   - action: 這次收到的事件
    /// - Returns: 接下來要執行的 Effect，沒有就回 `.none`
    func core(state: inout State, action: Action) -> Effect<Action> {
        let reason = state.block.reason
        switch action {
        case .view(.resolutionTapped(let resolution)):
            guard state.block.resolutions.contains(resolution) else {
                return .none
            }

            state.hasFailedUnlock = false
            guard resolution.needsConfirmation else {
                return .send(.delegate(.resolutionRequested(resolution, reason: reason)))
            }

            state.destination = .confirmation(of: resolution, for: reason)
            return .none

        case .view(.migrationStatusButtonTapped):
            guard case .switchAborted = reason else {
                return .none
            }

            state.hasFailedUnlock = false
            return .send(.delegate(.migrationStatusUnlockRequested))

        case .migrationStatusUnlocked:
            guard case .switchAborted(let attentionReason) = reason else {
                return .none
            }

            state.destination = .migrationStatus(
                MigrationStatusFeature.State(
                    mode: .needsAttention(attentionReason),
                    blockReason: reason
                )
            )
            return .none

        case .view(.migrationStatusCloseButtonTapped), .view(.sceneEnteredBackground):
            // 狀態頁有筆數與問題紀錄：回到前景時要重新解鎖才能再看
            if case .migrationStatus? = state.destination {
                state.destination = nil
            }
            return .none

        case .destination(.presented(.alert(.confirm(let resolution)))):
            return .send(.delegate(.resolutionRequested(resolution, reason: reason)))

        case .delegate, .destination:
            return .none
        }
    }
}
