//
//  BiometryKind+TestSupport.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/30.
//

import BuyLedgerSharedCapabilities

@testable import BuyLedger

// MARK: - Computed Properties

extension BiometricAuthService.BiometryKind {

    /// 共用模組對應的種類；共用模組的型別不是 `Sendable`，不能直接當作測試的參數
    var shared: SharedCapabilities.BiometryKind {
        switch self {
        case .faceID:
            .FACE

        case .touchID:
            .FINGERPRINT

        case .unavailable:
            .UNAVAILABLE
        }
    }
}
