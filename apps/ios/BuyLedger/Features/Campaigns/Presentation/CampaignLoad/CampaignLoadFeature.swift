//
//  CampaignLoadFeature.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/10/8.
//

import ComposableArchitecture
import Foundation
import OSLog

/// 載入開團並評估自動結單，將資料與載入狀態提供給容器及列表
@Reducer
struct CampaignLoadFeature {

    // MARK: - State

    /// 開團與載入狀態的共用來源
    @ObservableState
    struct State: Equatable {

        /// 與容器共用的開團資料
        @Shared var campaigns: [Campaign]

        /// 是否正在讀取開團
        @Shared var isLoading: Bool

        /// 是否已成功讀取開團
        @Shared var hasLoaded: Bool

        /// 列表持續顯示的讀取失敗訊息
        @Shared var errorMessage: LocalizedStringResource?

        /// 帳本內容改變時要不要重新讀取；自動結單寫入期間暫停
        var refreshGate = LedgerRefreshGate()

        /// 建立開團引用與獨立的載入狀態
        ///
        /// - Parameter campaigns: 容器持有的開團引用
        init(campaigns: Shared<[Campaign]>) {
            self._campaigns = campaigns
            self._isLoading = Shared(value: false)
            self._hasLoaded = Shared(value: false)
            self._errorMessage = Shared(value: nil)
        }
    }

    // MARK: - Action

    /// 父層請求、變更通知、向父層回報的結果與讀寫回應
    enum Action {

        /// 交給容器處理的結果
        ///
        /// - Parameter action: 讀到的開團已套用，或載入、自動結單失敗
        case delegate(Delegate)

        /// 自動結單的持久化結果
        ///
        /// - Parameter result: 全部成功或首次失敗
        case autoCloseResponse(Result<Void, PersistenceError>)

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

        /// 載入流程需要容器處理的結果
        @CasePathable
        enum Delegate: Equatable {

            /// 載入失敗，列表已取得持續顯示的訊息
            case loadFailed

            /// 自動結單寫入失敗，請容器呈現既有通知
            case autoCloseFailed

            /// 讀到的開團已經套用，容器更新詳情
            case contentApplied
        }
    }

    // MARK: - Dependencies

    /// 開團讀取與自動結單的持久化能力
    @Dependency(\.campaignService) private var campaignService

    /// 收到讀取結果時評估結單的現在時間
    @Dependency(\.date) private var date

    /// 結單日期所屬的行事曆與時區
    @Dependency(\.calendar) private var calendar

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

    /// 處理載入請求、變更通知及讀寫回應，共用資料一律在 reducer 內更新
    ///
    /// - Parameters:
    ///   - state: 開團與載入狀態
    ///   - action: 父層請求、變更通知或讀寫結果
    /// - Returns: 讀取、寫回或交給容器的委派
    func core(state: inout State, action: Action) -> Effect<Action> {
        switch action {
        case .delegate:
            return .none

        case .autoCloseResponse(.success):
            return finishAutoClose(state: &state)

        case .autoCloseResponse(.failure):
            return .merge(
                .send(.delegate(.autoCloseFailed)),
                finishAutoClose(state: &state)
            )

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
    /// - Parameter state: 要更新的載入狀態，開始讀取時改為載入中並清除舊的失敗訊息
    /// - Returns: 讀取開團的 Effect；已載入或載入中時為 `.none`
    func loadCampaigns(state: inout State) -> Effect<Action> {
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
    /// - Returns: 後續的讀取、寫回或交給容器的委派
    func receive(_ outcome: Outcome, state: inout State) -> Effect<Action> {
        let isFirstLoad = state.isLoading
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
            isFirstLoad: isFirstLoad,
            isSuccess: isSuccess
        ) {
        case .apply, .keepContent:
            return apply(outcome.campaigns, isFirstLoad: isFirstLoad, state: &state)

        case .applyThenRefresh:
            let applied = apply(outcome.campaigns, isFirstLoad: isFirstLoad, state: &state)
            // 自動結單寫完後會重新讀取，這次不必先讀
            guard !state.refreshGate.isHoldingRefreshes else {
                return applied
            }
            return .merge(applied, read(sequence: currentSequence))

        case .discard:
            return .none

        case .readAgain:
            return read(sequence: currentSequence)
        }
    }

    /// 套用開團讀取結果；第一次載入失敗時顯示原因，重新讀取失敗時保留目前的開團
    ///
    /// - Parameters:
    ///   - campaigns: 開團清單或讀取失敗
    ///   - isFirstLoad: 是否為第一次載入的結果
    ///   - state: 接收結果的共用資料與旗標
    /// - Returns: 交給容器的委派與自動結單的寫回
    func apply(
        _ campaigns: Result<[Campaign], PersistenceError>,
        isFirstLoad: Bool,
        state: inout State
    ) -> Effect<Action> {
        state.$isLoading.withLock {
            $0 = false
        }
        switch campaigns {
        case .success(let loaded):
            return applyLoadedCampaigns(loaded, state: &state)

        case .failure(let error):
            guard isFirstLoad else {
                AppLogger.persistence.warning(
                    "開團重新讀取失敗，保留目前的內容：\(String(describing: error))"
                )
                return .none
            }
            state.$hasLoaded.withLock {
                $0 = false
            }
            state.$errorMessage.withLock {
                $0 = "campaigns.list.message.campaignsLoadedTry"
            }
            return .send(.delegate(.loadFailed))
        }
    }

    /// 更新共用開團；這次啟動第一次取得內容時，再依序持久化已過結單日的狀態
    ///
    /// - Parameters:
    ///   - loaded: 讀取的開團
    ///   - state: 要更新的載入狀態
    /// - Returns: 交給容器的套用委派，狀態有改變時另外依序寫回，首筆失敗即停止
    func applyLoadedCampaigns(_ loaded: [Campaign], state: inout State) -> Effect<Action> {
        // 重新讀取不判斷結單，否則剛改回進行中的開團會立刻又被結單
        let isFirstContent = !state.hasLoaded
        state.$hasLoaded.withLock {
            $0 = true
        }
        state.$errorMessage.withLock {
            $0 = nil
        }
        guard isFirstContent else {
            state.$campaigns.withLock {
                $0 = loaded
            }
            return .send(.delegate(.contentApplied))
        }
        let now = date.now
        var transitioned: [Campaign] = []
        let updated = loaded.map { campaign in
            let evaluated = campaign.evaluatingAutoClose(asOf: now, calendar: calendar)
            if evaluated.status != campaign.status {
                transitioned.append(evaluated)
            }
            return evaluated
        }
        state.$campaigns.withLock {
            $0 = updated
        }
        guard !transitioned.isEmpty else {
            return .send(.delegate(.contentApplied))
        }
        state.refreshGate.isHoldingRefreshes = true
        let campaignService = campaignService
        return .merge(
            .send(.delegate(.contentApplied)),
            .run { [transitioned] send in
                do throws(PersistenceError) {
                    for campaign in transitioned {
                        try await campaignService.saveCampaign(campaign)
                    }
                    await send(.autoCloseResponse(.success(())))
                } catch {
                    await send(.autoCloseResponse(.failure(error)))
                }
            }
        )
    }

    /// 自動結單寫完或中途失敗後恢復重新讀取，並讀一次目前保存的開團
    ///
    /// - Parameter state: 開團與載入狀態
    /// - Returns: 重新讀取的 Effect
    func finishAutoClose(state: inout State) -> Effect<Action> {
        state.refreshGate.isHoldingRefreshes = false
        let sequence = ledgerChangeClient.currentSequence()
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
