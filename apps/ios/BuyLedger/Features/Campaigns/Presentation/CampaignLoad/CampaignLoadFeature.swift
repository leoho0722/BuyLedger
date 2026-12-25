//
//  CampaignLoadFeature.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/10/8.
//

import ComposableArchitecture
import OSLog

/// 讀取開團，供訂單的開團投影使用；只讀不寫，開團、總覽與分析由共用 Store 自己讀取
@Reducer
struct CampaignLoadFeature {

    // MARK: - State

    /// 讀到的開團與載入狀態
    @ObservableState
    struct State: Equatable {

        /// 讀到的開團
        var campaigns: [Campaign] = []

        /// 第一次載入是否還在進行
        var isLoading = false

        /// 是否已成功讀取開團
        var hasLoaded = false

        /// 第一次載入是否失敗，而且還沒有再讀一次
        var hasFirstLoadFailed = false

        /// 帳本內容改變時要不要重新讀取
        var refreshGate = LedgerRefreshGate()
    }

    // MARK: - Action

    /// 父層請求、變更通知與讀取結果
    enum Action {

        /// 一次載入或重新讀取的開團讀取結果
        ///
        /// - Parameter outcome: 開團清單或讀取失敗
        case campaignsResponse(Outcome)

        /// 父層要求載入，載入中或已成功載入時略過
        case loadRequested

        /// 父層轉來的帳本變更通知，依閘門決定要不要重新讀取
        ///
        /// - Parameter sequence: 通知帶來的變更序號
        case refreshRequested(sequence: Int64)
    }

    // MARK: - Dependencies

    /// 開團讀取的持久化能力
    @Dependency(\.campaignService) private var campaignService

    /// 讀取帳本目前的變更序號
    @Dependency(\.ledgerChangeClient) private var ledgerChangeClient

    // MARK: - Body

    /// 組合開團載入的事件處理
    var body: some ReducerOf<Self> {
        Reduce(core)
    }
}

// MARK: - Nested Types

extension CampaignLoadFeature {

    /// 一次開團讀取的成功或失敗結果
    struct Outcome: Sendable {

        /// 開團清單或讀取失敗
        let campaigns: Result<[Campaign], PersistenceError>

        /// 這次讀取開始之前的變更序號
        let sequence: Int64
    }

    /// 第一次載入與重新讀取共用的取消識別
    enum CancelID {

        /// 讀取開團
        case read
    }
}

// MARK: - Private Method

private extension CampaignLoadFeature {

    /// 處理載入請求、變更通知與讀取結果
    ///
    /// - Parameters:
    ///   - state: 開團與載入狀態
    ///   - action: 父層請求、變更通知或讀取結果
    /// - Returns: 讀取開團的 Effect，不需要讀取時為 `.none`
    func core(state: inout State, action: Action) -> Effect<Action> {
        switch action {
        case .campaignsResponse(let outcome):
            return receive(outcome, state: &state)

        case .loadRequested:
            return loadCampaigns(state: &state)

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
        }
    }

    /// 讀取開團；載入中或已成功讀取時略過
    ///
    /// - Parameter state: 要更新的載入狀態，開始讀取時改為載入中
    /// - Returns: 讀取開團的 Effect；已載入或載入中時為 `.none`
    func loadCampaigns(state: inout State) -> Effect<Action> {
        guard !state.isLoading, !state.hasLoaded else {
            return .none
        }
        state.isLoading = true
        state.hasFirstLoadFailed = false
        let sequence = ledgerChangeClient.currentSequence()
        state.refreshGate.beginRead(sequence: sequence)
        return read(sequence: sequence)
    }

    /// 讀取開團，結果以 `campaignsResponse` 送回；開始時取消前一次讀取
    ///
    /// - Parameter sequence: 讀取開始之前的變更序號
    /// - Returns: 讀取開團的 Effect
    func read(sequence: Int64) -> Effect<Action> {
        let campaignService = campaignService
        return .run { send in
            let campaigns: Result<[Campaign], PersistenceError>
            do throws(PersistenceError) {
                campaigns = .success(try await campaignService.fetchCampaigns())
            } catch {
                campaigns = .failure(error)
            }
            await send(.campaignsResponse(Outcome(campaigns: campaigns, sequence: sequence)))
        }
        .cancellable(id: CancelID.read, cancelInFlight: true)
    }

    /// 依閘門決定讀取結果要套用、丟棄或再讀一次
    ///
    /// - Parameters:
    ///   - outcome: 開團讀取結果
    ///   - state: 開團與載入狀態
    /// - Returns: 後續的讀取，沒有時為 `.none`
    func receive(_ outcome: Outcome, state: inout State) -> Effect<Action> {
        let currentSequence = ledgerChangeClient.currentSequence()
        let isSuccess: Bool
        switch outcome.campaigns {
        case .success:
            isSuccess = true

        case .failure:
            isSuccess = false
        }
        switch state.refreshGate.finishRead(
            sequence: outcome.sequence,
            currentSequence: currentSequence,
            isFirstLoad: state.isLoading,
            isSuccess: isSuccess
        ) {
        case .apply, .keepContent:
            apply(outcome.campaigns, state: &state)
            return .none

        case .applyThenRefresh:
            apply(outcome.campaigns, state: &state)
            return read(sequence: currentSequence)

        case .discard:
            return .none

        case .readAgain:
            return read(sequence: currentSequence)
        }
    }

    /// 套用開團讀取結果；失敗時保留目前的開團，第一次載入失敗後下一次要求會再讀
    ///
    /// - Parameters:
    ///   - campaigns: 開團清單或讀取失敗
    ///   - state: 接收結果的開團與旗標
    func apply(_ campaigns: Result<[Campaign], PersistenceError>, state: inout State) {
        state.isLoading = false
        switch campaigns {
        case .success(let loaded):
            state.hasLoaded = true
            state.hasFirstLoadFailed = false
            state.campaigns = loaded

        case .failure(let error):
            state.hasFirstLoadFailed = !state.hasLoaded
            AppLogger.persistence.warning(
                "開團讀取失敗，訂單沿用目前的開團：\(String(describing: error))"
            )
        }
    }
}
