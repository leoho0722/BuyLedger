//
//  StubBiometricAuthenticator.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedCapabilities
import KotlinRuntime

@testable import BuyLedger

/// 固定回報 Face ID 驗證成功的本機驗證能力
final class StubBiometricAuthenticator: KotlinBase, SharedCapabilities.BiometricAuthenticator {

    // MARK: - Internal Method

    /// 固定表示可以驗證
    ///
    /// - Returns: `true`
    func isAvailable() -> Bool {
        true
    }

    /// 固定回報 Face ID
    ///
    /// - Returns: Face ID
    func biometryKind() -> SharedCapabilities.BiometryKind {
        .FACE_ID
    }

    /// 固定回報驗證成功
    ///
    /// - Parameter reason: 不使用
    /// - Returns: 驗證成功
    func authenticate(reason: String) async throws -> SharedCapabilities.AuthenticationResult {
        .SUCCESS
    }
}
