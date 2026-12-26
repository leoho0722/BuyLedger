//
//  AppSessionViewState.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedCapabilities
import BuyLedgerSharedPresentation

/// App 層級的值：啟動階段、App 鎖定與寫入失敗的通知，所有視窗共用一份
struct AppSessionViewState: SharedViewState, Equatable, Sendable {

    // MARK: - Properties

    /// 主內容能不能出現，不受 App 鎖定影響
    var phase: Phase

    /// App 鎖定畫面的內容
    var lock: AppLockViewState

    /// 是否以鎖定畫面蓋住主內容
    var showsLockScreen: Bool

    /// 裝置上舊資料的狀態；主內容可以出現之前視為沒有
    var legacyData: LegacyDataState

    /// 畫面關閉後才失敗的寫入總數；關閉通知時要連同它一起送回
    var lateFailureCount: Int64

    /// 是否有還沒告知使用者的寫入失敗
    var showsLateFailureNotice: Bool
}

// MARK: - Init

extension AppSessionViewState {

    /// 由共用模組的 App 狀態建立
    ///
    /// - Parameters:
    ///   - state: 共用模組的 App 狀態
    ///   - reader: 記下讀不懂的欄位
    @MainActor
    init(
        _ state: SharedPresentation.session.AppSessionState,
        reader: SharedFieldReader
    ) {
        self.init(
            phase: Phase(state.phase, reader: reader),
            lock: AppLockViewState(state.lock),
            showsLockScreen: state.showsLockScreen,
            legacyData: state.legacyData.map { LegacyDataState($0) } ?? .absent,
            lateFailureCount: state.lateFailureCount,
            showsLateFailureNotice: state.showsLateFailureNotice
        )
    }
}

// MARK: - Nested Types

extension AppSessionViewState {

    /// 啟動的階段
    enum Phase: Equatable, Sendable {

        /// 正在判斷能不能顯示主內容，通常很快，不顯示任何內容
        case checking

        /// 正在更新資料
        case preparing

        /// 不能顯示主內容，由使用者決定
        ///
        /// - Parameter viewState: 阻擋畫面的內容
        case blocked(LaunchBlockViewState)

        /// SwiftData 打不開，要先復原它的檔案再重新啟動
        ///
        /// - Parameter viewState: 失敗畫面的內容
        case storeUnavailable(PersistenceFailureViewState)

        /// 可以顯示主內容
        case ready
    }
}

private extension AppSessionViewState.Phase {

    /// 由共用模組的啟動階段建立
    ///
    /// - Parameters:
    ///   - phase: 共用模組的啟動階段
    ///   - reader: 記下讀不懂的欄位
    @MainActor
    init(
        _ phase: any SharedPresentation.session.LaunchPhase,
        reader: SharedFieldReader
    ) {
        switch phase.sealedType() {
        case .preparing(let preparing):
            self = preparing.value.isUpdatingData ? .preparing : .checking

        case .needsResolution(let prompt):
            self.init(prompt: prompt.value, reader: reader)

        case .relaunchRequired:
            self = .storeUnavailable(PersistenceFailureViewState(phase: .relaunchRequired))

        case .dataAvailable:
            self = .ready
        }
    }

    /// 由共用模組的處置畫面建立；復原 SwiftData 從確認到結束都在失敗畫面進行
    ///
    /// - Parameters:
    ///   - prompt: 共用模組的處置畫面
    ///   - reader: 記下讀不懂的欄位
    @MainActor
    init(
        prompt: SharedPresentation.session.LaunchPhase.NeedsResolution,
        reader: SharedFieldReader
    ) {
        let details = prompt.details
        let confirmation = prompt.confirmation.flatMap { LaunchSelection(code: $0.code) }
        let isConfirmingRecovery = confirmation == .resolution(.recoverLegacyStore)
        let resolving = prompt.resolvingCode.flatMap { LaunchSelection(code: $0) }
        guard let explanation = LaunchExplanation(text: details.explanation) else {
            reader.reportUnreadable("explanation")
            self = .blocked(
                LaunchBlockViewState(block: LaunchBlock(reason: .stateFileUnavailable))
            )
            return
        }

        guard var block = explanation.block,
              explanation.recoveryFailureReason == nil,
              !isConfirmingRecovery,
              resolving != .resolution(.recoverLegacyStore) else {
            self = .storeUnavailable(
                PersistenceFailureViewState(
                    recoveryFailureReason: explanation.recoveryFailureReason,
                    isConfirmingRecovery: isConfirmingRecovery,
                    returnsToBlockOnCancel: explanation.block != nil
                        && explanation.recoveryFailureReason != nil
                )
            )
            return
        }

        block.hasFailedResolution = details.hasFailedResolution
        var resolution: LaunchResolution?
        if case .resolution(let selected) = confirmation {
            resolution = selected
        }
        self = .blocked(
            LaunchBlockViewState(
                block: block,
                confirmation: resolution,
                hasFailedUnlock: prompt.hasFailedUnlock,
                isMigrationStatusPresented: prompt.isMigrationStatusPresented
            )
        )
    }
}

// MARK: - Computed Properties

extension AppSessionViewState {

    /// 是否正在呈現處置的確認視窗或資料遷移狀態頁；主內容可以出現之後固定為 `false`
    var isPresentingModal: Bool {
        switch phase {
        case .blocked(let viewState):
            viewState.isPresentingModal

        case .storeUnavailable(let viewState):
            viewState.isConfirmingRecovery

        case .checking, .preparing, .ready:
            false
        }
    }

    #if DEBUG

    /// Preview 與畫面快照使用的固定內容：主內容可以出現，沒有鎖定
    static var sample: Self {
        Self(
            phase: .ready,
            lock: AppLockViewState(biometryKind: .faceID),
            showsLockScreen: false,
            legacyData: .imported,
            lateFailureCount: 0,
            showsLateFailureNotice: false
        )
    }

    #endif
}
