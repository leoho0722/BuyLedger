//
//  AppSessionViewState.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedCapabilities
import BuyLedgerSharedPresentation

/// App 層級的值：啟動階段、App 鎖定、介面語言、收集紀錄的同意與寫入失敗的通知，所有視窗共用一份
struct AppSessionViewState: SharedViewState, Equatable, Sendable {

    // MARK: - Properties

    /// 主內容能不能出現，不受 App 鎖定影響
    var phase: Phase

    /// App 鎖定畫面的內容
    var lock: AppLockViewState

    /// 是否以鎖定畫面蓋住主內容
    var showsLockScreen: Bool

    /// 目前選用的介面語言
    var language: AppLanguage

    /// 是否同意收集使用情形、當機與執行速度的紀錄；第一個值就是保存的選擇
    var telemetryConsent: TelemetryConsent

    /// 是否要先請使用者選擇要不要收集紀錄，選了才顯示主內容
    var needsTelemetryConsent: Bool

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
            phase: Phase(
                state.phase,
                isScreenLockMissing: state.lock.isScreenLockMissing,
                reader: reader
            ),
            lock: AppLockViewState(state.lock),
            showsLockScreen: state.showsLockScreen,
            language: AppLanguage(state.language),
            telemetryConsent: TelemetryConsent(state.telemetryConsent),
            needsTelemetryConsent: state.needsTelemetryConsent,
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

        /// 正在執行使用者選的處置
        case preparing

        /// 帳本不能使用，由使用者決定
        ///
        /// - Parameter viewState: 阻擋畫面的內容
        case blocked(LedgerFailureViewState)

        /// 可以顯示主內容
        case ready
    }
}

private extension AppSessionViewState.Phase {

    /// 由共用模組的啟動階段建立
    ///
    /// - Parameters:
    ///   - phase: 共用模組的啟動階段
    ///   - isScreenLockMissing: 上一次驗證時裝置是否沒有設定密碼
    ///   - reader: 記下讀不懂的欄位
    @MainActor
    init(
        _ phase: any SharedPresentation.session.LaunchPhase,
        isScreenLockMissing: Bool,
        reader: SharedFieldReader
    ) {
        switch phase.sealedType() {
        case .preparing(let preparing):
            self = preparing.value.isUpdatingData ? .preparing : .checking

        case .needsResolution(let prompt):
            self = .blocked(
                LedgerFailureViewState(
                    prompt.value,
                    isScreenLockMissing: isScreenLockMissing,
                    reader: reader
                )
            )

        case .relaunchRequired:
            // 啟動準備不會要求重新啟動
            self = .preparing

        case .dataAvailable:
            self = .ready
        }
    }
}

// MARK: - Computed Properties

extension AppSessionViewState {

    /// 主內容能不能出現、能不能讀取資料庫；鎖定時仍為 `true`
    var isDataAvailable: Bool {
        phase == .ready
    }

    /// 是否正在呈現處置的確認視窗；主內容可以出現之後固定為 `false`
    var isPresentingModal: Bool {
        switch phase {
        case .blocked(let viewState):
            viewState.isConfirming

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
            language: .traditionalChinese,
            telemetryConsent: .denied,
            needsTelemetryConsent: false,
            legacyData: .imported,
            lateFailureCount: 0,
            showsLateFailureNotice: false
        )
    }

    #endif
}
