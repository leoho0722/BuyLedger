//
//  SharedBiometricAuthenticator.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedCapabilities
import Foundation
import KotlinRuntime

/// 以 `BiometricAuthService` 提供共用程式碼的本機驗證
final class SharedBiometricAuthenticator: KotlinBase, SharedCapabilities.BiometricAuthenticator {

    // MARK: - Properties

    /// 系統驗證對話框的理由依這個系統語言顯示，不使用 App 的語言偏好
    private let locale: Locale

    /// 取用本機驗證服務
    private let makeService: MakeService

    // MARK: - Init

    /// 指定理由的語言與取用本機驗證服務的方式，建立時不取用服務
    ///
    /// - Parameters:
    ///   - locale: 目前系統語言
    ///   - makeService: 每次呼叫時取用本機驗證服務
    init(locale: Locale, makeService: @escaping MakeService) {
        self.locale = locale
        self.makeService = makeService
        super.init()
    }

    // MARK: - Internal Method

    /// 裝置目前能不能進行本機驗證
    ///
    /// - Returns: 可以驗證時為 `true`
    func isAvailable() -> Bool {
        makeService().isAvailable()
    }

    /// 裝置支援的生物辨識種類
    ///
    /// - Returns: 生物辨識種類
    func biometryKind() -> SharedCapabilities.BiometryKind {
        switch makeService().biometryType() {
        case .faceID:
            return .FACE

        case .touchID:
            return .FINGERPRINT

        case .unavailable:
            return .UNAVAILABLE
        }
    }

    /// 要求一次本機驗證
    ///
    /// - Parameter purpose: 驗證的用途，決定系統驗證對話框顯示的理由
    /// - Returns: 驗證結果
    /// - Throws: 呼叫端被取消時丟出 `CancellationError`
    func authenticate(
        purpose: SharedCapabilities.BiometricAuthenticationPurpose
    ) async throws -> SharedCapabilities.AuthenticationResult {
        let service = makeService()
        let result = await service.authenticate(reason(for: purpose))
        try Task.checkCancellation()
        switch result {
        case .success:
            return .SUCCESS

        case .failure:
            return .FAILURE

        case .cancelled:
            return .CANCELLED
        }
    }
}

// MARK: - Private Method

private extension SharedBiometricAuthenticator {

    /// 把驗證的用途換成系統驗證對話框顯示的理由
    ///
    /// - Parameter purpose: 驗證的用途
    /// - Returns: 依系統語言解析的理由
    func reason(for purpose: SharedCapabilities.BiometricAuthenticationPurpose) -> String {
        switch purpose {
        case .UNLOCK_APP, .ENABLE_APP_LOCK:
            // 開啟 App 鎖定與解鎖使用同一句
            return AppLanguage.resolve(
                LocalizedStringResource("settings.preference.label.authenticateUnlockApp"),
                locale: locale
            )
        }
    }
}

// MARK: - Nested Types

extension SharedBiometricAuthenticator {

    /// 取用本機驗證服務
    ///
    /// - Returns: 目前使用的本機驗證服務
    typealias MakeService = @Sendable () -> BiometricAuthService
}
