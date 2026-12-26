//
//  OrdersLoadFeature.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/10/8.
//

import ComposableArchitecture
import Foundation
import OSLog

/// 只讀取訂單，提供容器與畫面共用的載入狀態
@Reducer
struct OrdersLoadFeature {

    // MARK: - State

    /// 訂單與載入狀態的共用來源
    @ObservableState
    struct State: Equatable {

        /// 與容器共用的訂單資料
        @Shared var orders: [LedgerOrder]

        /// 是否正在讀取訂單
        @Shared var isLoading: Bool

        /// 是否已成功讀取訂單
        @Shared var hasLoaded: Bool

        /// 持續顯示的訂單讀取失敗訊息
        @Shared var errorMessage: LocalizedStringResource?

        /// 帳本內容改變時要不要重新讀取
        var refreshGate = LedgerRefreshGate()

        /// 建立訂單引用與獨立的載入狀態
        ///
        /// - Parameter orders: 容器持有的訂單引用
        init(orders: Shared<[LedgerOrder]>) {
            self._orders = orders
            self._isLoading = Shared(value: false)
            self._hasLoaded = Shared(value: false)
            self._errorMessage = Shared(value: nil)
        }
    }

    // MARK: - Action

    /// 父層的載入請求、變更通知、完整讀取結果與委派
    enum Action {

        /// 交給容器處理的讀取結果
        ///
        /// - Parameter delegate: 載入流程的結果
        case delegate(Delegate)

        /// 父層要求載入，載入中或已載入時略過
        case loadRequested

        /// 一次載入或重新讀取的訂單讀取結果
        ///
        /// - Parameter outcome: 訂單清單或讀取失敗
        case loadResponse(Outcome)

        /// 父層轉來的帳本變更通知，依閘門決定要不要重新讀取
        ///
        /// - Parameter sequence: 通知帶來的變更序號
        case refreshRequested(sequence: Int64)

        /// 載入流程需要容器處理的結果
        @CasePathable
        enum Delegate: Equatable {

            /// 訂單載入失敗，共用狀態已保留失敗訊息
            case loadFailed

            /// 讀到的訂單已經套用，容器更新詳情
            case contentApplied
        }
    }

    // MARK: - Dependencies

    /// 訂單清單的讀取入口
    @Dependency(\.orderService) private var orderService

    /// 讀取帳本目前的變更序號
    @Dependency(\.ledgerChangeClient) private var ledgerChangeClient

    // MARK: - Body

    /// 組合載入請求與讀取回應的處理
    var body: some ReducerOf<Self> {
        Reduce(core)
    }
}

// MARK: - Nested Types

extension OrdersLoadFeature {

    /// 一次訂單讀取的成功或失敗結果
    struct Outcome: Sendable {

        /// 訂單清單或讀取失敗
        let orders: Result<[LedgerOrder], PersistenceError>

        /// 這次讀取開始之前的變更序號
        let sequence: Int64
    }

    /// 第一次載入與重新讀取共用的取消識別
    enum CancelID {

        /// 讀取訂單
        case read
    }
}

// MARK: - Internal Method

extension OrdersLoadFeature {

    /// 容器套用寫入結果時呼叫：取消已經開始的讀取並重新讀取一次
    ///
    /// - Parameters:
    ///   - sequence: 目前的變更序號
    ///   - state: 訂單與載入狀態
    /// - Returns: 讀取效果；不需要或要稍後再讀時為 `.none`
    func restartRefresh(sequence: Int64, state: inout State) -> Effect<Action> {
        guard state.refreshGate.restartRefresh(
            sequence: sequence,
            hasLoaded: state.hasLoaded,
            isLoading: state.isLoading
        ) else {
            return .none
        }
        return read(sequence: sequence)
    }
}

// MARK: - Private Method

private extension OrdersLoadFeature {

    /// 去重載入請求、依閘門處理變更通知，並在 reducer 內套用讀取結果
    ///
    /// - Parameters:
    ///   - state: 訂單與載入狀態
    ///   - action: 父層請求、變更通知或讀取結果
    /// - Returns: 讀取效果或交給容器的委派
    func core(state: inout State, action: Action) -> Effect<Action> {
        switch action {
        case .delegate:
            return .none

        case .loadRequested:
            guard !state.isLoading, !state.hasLoaded else {
                return .none
            }
            state.$isLoading.withLock {
                $0 = true
            }
            state.$errorMessage.withLock {
                $0 = nil
            }
            let sequence = ledgerChangeClient.currentSequence()
            state.refreshGate.beginRead(sequence: sequence)
            return read(sequence: sequence)

        case .refreshRequested(let sequence):
            let currentSequence = ledgerChangeClient.currentSequence()
            guard state.refreshGate.requestRefresh(
                sequence: sequence,
                currentSequence: currentSequence,
                hasLoaded: state.hasLoaded,
                isLoading: state.isLoading
            ) else {
                return .none
            }
            return read(sequence: currentSequence)

        case .loadResponse(let outcome):
            return receive(outcome, state: &state)
        }
    }

    /// 讀取訂單，完成後只送出一次成功或失敗回應；開始時取消前一次讀取
    ///
    /// - Parameter sequence: 讀取開始之前的變更序號
    /// - Returns: 帶有訂單讀取結果的載入效果
    func read(sequence: Int64) -> Effect<Action> {
        let orderService = orderService
        return .run { send in
            let orders: Result<[LedgerOrder], PersistenceError>
            do throws(PersistenceError) {
                orders = .success(try await orderService.fetchOrders())
            } catch {
                orders = .failure(error)
            }
            await send(.loadResponse(Outcome(orders: orders, sequence: sequence)))
        }
        .cancellable(id: CancelID.read, cancelInFlight: true)
    }

    /// 依閘門決定讀取結果要套用、丟棄或再讀一次
    ///
    /// - Parameters:
    ///   - outcome: 訂單讀取結果
    ///   - state: 訂單與載入狀態
    /// - Returns: 後續的讀取或交給容器的委派
    func receive(_ outcome: Outcome, state: inout State) -> Effect<Action> {
        let isFirstLoad = state.isLoading
        let currentSequence = ledgerChangeClient.currentSequence()
        let isSuccess: Bool
        switch outcome.orders {
        case .success:
            isSuccess = true

        case .failure:
            isSuccess = false
        }
        switch state.refreshGate.finishRead(
            sequence: outcome.sequence,
            currentSequence: currentSequence,
            isFirstLoad: isFirstLoad,
            isSuccess: isSuccess
        ) {
        case .apply, .keepContent:
            return apply(outcome.orders, isFirstLoad: isFirstLoad, state: &state)

        case .applyThenRefresh:
            return .merge(
                apply(outcome.orders, isFirstLoad: isFirstLoad, state: &state),
                read(sequence: currentSequence)
            )

        case .discard:
            return .none

        case .readAgain:
            return read(sequence: currentSequence)
        }
    }

    /// 套用訂單讀取結果；第一次載入失敗時顯示原因，重新讀取失敗時保留目前的訂單
    ///
    /// - Parameters:
    ///   - orders: 訂單清單或讀取失敗
    ///   - isFirstLoad: 是否為第一次載入的結果
    ///   - state: 接收結果的共用資料與旗標
    /// - Returns: 交給容器的委派，重新讀取失敗時沒有後續效果
    func apply(
        _ orders: Result<[LedgerOrder], PersistenceError>,
        isFirstLoad: Bool,
        state: inout State
    ) -> Effect<Action> {
        state.$isLoading.withLock {
            $0 = false
        }
        switch orders {
        case .success(let orders):
            state.$hasLoaded.withLock {
                $0 = true
            }
            state.$errorMessage.withLock {
                $0 = nil
            }
            state.$orders.withLock {
                $0 = orders
            }
            return .send(.delegate(.contentApplied))

        case .failure(let error):
            guard isFirstLoad else {
                AppLogger.persistence.warning(
                    "訂單重新讀取失敗，保留目前的內容：\(String(describing: error))"
                )
                return .none
            }
            state.$hasLoaded.withLock {
                $0 = false
            }
            state.$errorMessage.withLock {
                $0 = "orders.general.message.ordersLoadedTry"
            }
            return .send(.delegate(.loadFailed))
        }
    }
}
