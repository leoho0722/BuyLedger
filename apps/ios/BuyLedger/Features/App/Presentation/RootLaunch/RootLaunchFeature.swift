//
//  RootLaunchFeature.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/10/9.
//

import ComposableArchitecture
import OSLog

/// 啟動時決定主內容能不能出現、載入共用幣別清單，並把系統重大時間變更與帳本變更交給根功能
@Reducer
struct RootLaunchFeature {

    // MARK: - State

    /// 啟動載入功能狀態
    @ObservableState
    struct State: Equatable {

        /// 啟動時從快取載入的記憶體內共用幣別清單
        @Shared(.currencyCodes) var currencyCodes: [CurrencyCode]

        /// 能不能顯示主內容，只由 `updateGate(to:)` 改變
        private(set) var gate = MigrationStatus.LaunchGate.ready

        /// 不能顯示主內容時的阻擋畫面，其他時候為 `nil`
        @Presents var block: LaunchBlockFeature.State?

        /// 等使用者解鎖之後才能交給遷移引擎的工作；`refreshReport` 代表阻擋畫面要打開狀態頁
        var requestAwaitingUnlock: MigrationRequest?

        /// 是否已經訂閱帳本的變更序號與寫入失敗次數，重複放行時不再訂閱
        var isObservingLedgerChanges = false

        /// 改變關卡，阻擋畫面的內容一起更新
        ///
        /// - Parameter gate: 新的關卡
        mutating func updateGate(to gate: MigrationStatus.LaunchGate) {
            self.gate = gate
            if case .blocked(let block) = gate {
                self.block = LaunchBlockFeature.State(block: block)
            } else {
                block = nil
            }
        }
    }

    // MARK: - Action

    /// 啟動載入功能可處理的事件
    enum Action {

        /// 交給根功能處理的結果
        ///
        /// - Parameter delegate: 需要根功能處理的事件
        case delegate(Delegate)

        /// 啟動時讀取幣別快取的結果
        ///
        /// - Parameter outcome: 快取中的幣別清單或讀取失敗原因
        case currencyCodesResponse(Result<[CurrencyCode], CurrencyMetadataServiceError>)

        /// 根功能於 `view(.task)` 時送出，開始載入幣別、監聽時間變更並要求匯入與比對；再次送出時取代前一次時間監聽
        case loadRequested

        /// 根功能於 App 進入前景時送出，要求每日比對
        case dailyComparisonRequested

        /// 根功能於主內容出現之前送出，判斷主內容能不能出現；再次送出時取代前一次接收
        case preparationRequested

        /// 遷移引擎改變了關卡
        ///
        /// - Parameter gate: 新的關卡
        case gateChanged(MigrationStatus.LaunchGate)

        /// 阻擋畫面事件
        ///
        /// - Parameter action: 阻擋畫面的操作或委派
        case block(PresentationAction<LaunchBlockFeature.Action>)

        /// 根功能回報解鎖結果；沒有等待解鎖的動作時，只更新阻擋畫面的驗證失敗提示
        ///
        /// - Parameter isUnlocked: 是否已經解鎖
        case unlockFinished(isUnlocked: Bool)

        /// 需要根功能處理的事件
        @CasePathable
        enum Delegate: Equatable {

            /// 系統回報重大時間變更，根功能需重寫日期脈絡
            case significantTimeChanged

            /// 帳本內容改變或剛開始訂閱，根功能需請各載入功能判斷要不要重新讀取
            ///
            /// - Parameter sequence: 目前的變更序號
            case ledgerChanged(sequence: Int64)

            /// 畫面關閉後寫入失敗的累計次數改變或剛開始訂閱，根功能需判斷要不要告知使用者
            ///
            /// - Parameter count: 需要告知使用者的累計次數
            case lateWriteFailuresChanged(count: Int64)

            /// 使用者選的動作要先解鎖，根功能以 `unlockFinished(isUnlocked:)` 回報結果
            case unlockRequired

            /// 兩個資料庫都打不開，使用者選擇先復原 SwiftData
            case legacyStoreRecoveryRequested
        }
    }

    // MARK: - Dependencies

    /// 幣別清單的來源；App 啟動時向 ExchangeRate-API 的 `/codes` 下載，保存 7 天
    @Dependency(\.currencyMetadataService) private var currencyMetadataService

    /// 監聽系統重大時間變更，以刷新開團日期標題
    @Dependency(\.significantTimeChangeService) private var significantTimeChangeService

    /// 資料遷移的操作
    @Dependency(\.migrationService) private var migrationService

    /// 帳本的變更通知
    @Dependency(\.ledgerChangeClient) private var ledgerChangeClient

    /// 畫面關閉後寫入失敗的次數
    @Dependency(\.lateWriteFailureClient) private var lateWriteFailureClient

    // MARK: - Body

    /// 只負責組合 reducer，本功能自己的邏輯在 `core(state:action:)`
    var body: some ReducerOf<Self> {
        Reduce(core)
            .ifLet(\.$block, action: \.block) {
                LaunchBlockFeature()
            }
    }
}

// MARK: - Nested Types

extension RootLaunchFeature {

    /// 啟動載入功能用來取代既有工作的取消識別
    enum CancelID {

        /// 接收主內容能不能出現
        case preparation

        /// 系統重大時間變更監聽
        case significantTimeChanges

        /// 帳本變更監聽
        case ledgerChanges

        /// 畫面關閉後寫入失敗次數監聽
        case lateWriteFailures
    }
}

// MARK: - Private Method

private extension RootLaunchFeature {

    /// 依收到的事件更新啟動狀態，並回傳要執行的 Effect
    ///
    /// - Parameters:
    ///   - state: 目前的啟動狀態，直接就地修改
    ///   - action: 這次收到的事件
    /// - Returns: 接下來要執行的 Effect，沒有就回 `.none`
    func core(state: inout State, action: Action) -> Effect<Action> {
        switch action {
        case .delegate:
            return .none

        case .currencyCodesResponse(.success(let codes)) where !codes.isEmpty:
            state.$currencyCodes.withLock {
                $0 = codes
            }
            return .none

        case .currencyCodesResponse:
            AppLogger.persistence.warning("幣別快取讀取失敗或沒有資料，保留共用清單")
            return .none

        case .loadRequested:
            return RootLaunchOperations(
                service: currencyMetadataService,
                timeChangeService: significantTimeChangeService,
                migrationService: migrationService
            )
            .start()

        case .dailyComparisonRequested:
            // 主內容出現之後由 `loadRequested` 要求
            guard state.gate == .ready else {
                return .none
            }

            return sendRequest(.compareStoresDaily)

        case .preparationRequested:
            return .run { [migrationService] send in
                for await gate in migrationService.prepare() {
                    await send(.gateChanged(gate))
                }
            }
            .cancellable(id: CancelID.preparation, cancelInFlight: true)

        case .gateChanged(let gate):
            state.updateGate(to: gate)
            return updateLedgerObservation(state: &state)

        case .block(.presented(.delegate(.resolutionRequested(.recoverLegacyStore, _)))):
            return .send(.delegate(.legacyStoreRecoveryRequested))

        case .block(.presented(.delegate(.resolutionRequested(let resolution, let reason)))):
            let request = MigrationRequest.resolveBlock(resolution, reason: reason)
            guard resolution.needsUnlock else {
                return sendRequest(request)
            }

            state.requestAwaitingUnlock = request
            return .send(.delegate(.unlockRequired))

        case .block(.presented(.delegate(.migrationStatusUnlockRequested))):
            state.requestAwaitingUnlock = .refreshReport
            return .send(.delegate(.unlockRequired))

        case .block:
            return .none

        case .unlockFinished(let isUnlocked):
            let request = state.requestAwaitingUnlock
            state.requestAwaitingUnlock = nil
            state.block?.hasFailedUnlock = !isUnlocked
            guard isUnlocked, let request else {
                return .none
            }
            guard request == .refreshReport else {
                return sendRequest(request)
            }

            // 狀態頁出現時自己要求讀出內容；阻擋畫面已經關閉時沒有地方打開
            return state.block == nil
                ? .none
                : .send(.block(.presented(.migrationStatusUnlocked)))
        }
    }

    /// 主內容可以出現時訂閱帳本的變更序號與寫入失敗次數，離開時取消
    ///
    /// - Parameter state: 目前的啟動狀態，直接就地修改
    /// - Returns: 開始訂閱或取消訂閱的 Effect，狀態沒有改變時為 `.none`
    func updateLedgerObservation(state: inout State) -> Effect<Action> {
        guard state.gate == .ready else {
            guard state.isObservingLedgerChanges else {
                return .none
            }

            state.isObservingLedgerChanges = false
            return .merge(
                .cancel(id: CancelID.ledgerChanges),
                .cancel(id: CancelID.lateWriteFailures)
            )
        }

        guard !state.isObservingLedgerChanges else {
            return .none
        }

        state.isObservingLedgerChanges = true
        return .merge(
            .run { [ledgerChangeClient] send in
                for await sequence in ledgerChangeClient.changes() {
                    await send(.delegate(.ledgerChanged(sequence: sequence)))
                }
            }
            .cancellable(id: CancelID.ledgerChanges, cancelInFlight: true),
            .run { [lateWriteFailureClient] send in
                for await count in lateWriteFailureClient.counts() {
                    await send(.delegate(.lateWriteFailuresChanged(count: count)))
                }
            }
            .cancellable(id: CancelID.lateWriteFailures, cancelInFlight: true)
        )
    }

    /// 把一件工作交給遷移引擎
    ///
    /// - Parameter request: 要執行的工作
    /// - Returns: 送出後立刻結束的工作
    func sendRequest(_ request: MigrationRequest) -> Effect<Action> {
        .run { [migrationService] _ in
            migrationService.send(request)
        }
    }
}
