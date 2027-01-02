//
//  AppLockViewState.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedCapabilities
import BuyLedgerSharedPresentation

/// App 鎖定畫面顯示的值，由共用模組的鎖定狀態對映
struct AppLockViewState: Equatable, Sendable {

    // MARK: - Properties

    /// 裝置支援的生物辨識種類，決定解鎖按鈕的名稱
    var biometryKind: BiometricAuthService.BiometryKind

    /// 是否正在驗證，期間不能再要求一次
    var isAuthenticating = false

    /// 上一次驗證是否沒有通過
    var hasFailedAuthentication = false

    /// 沒有通過是不是因為裝置沒有設定密碼，要先設定才能解鎖
    var isScreenLockMissing = false
}

// MARK: - Init

extension AppLockViewState {

    /// 由共用模組的鎖定狀態建立
    ///
    /// - Parameter state: 共用模組的鎖定狀態
    init(_ state: SharedPresentation.session.AppLockState) {
        let biometryKind: BiometricAuthService.BiometryKind
        switch state.biometryKind {
        case .FACE:
            biometryKind = .faceID

        case .FINGERPRINT:
            biometryKind = .touchID

        case .UNAVAILABLE:
            biometryKind = .unavailable
        }
        self.init(
            biometryKind: biometryKind,
            isAuthenticating: state.isAuthenticating,
            hasFailedAuthentication: state.hasFailedAuthentication,
            isScreenLockMissing: state.isScreenLockMissing
        )
    }
}
