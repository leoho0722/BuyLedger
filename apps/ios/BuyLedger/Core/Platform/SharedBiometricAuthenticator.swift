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

    /// 取用本機驗證服務
    private let makeService: MakeService

    // MARK: - Init

    /// 指定取用本機驗證服務的方式，建立時不取用
    ///
    /// - Parameter makeService: 每次呼叫時取用本機驗證服務
    init(makeService: @escaping MakeService) {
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
            return .FACE_ID

        case .touchID:
            return .TOUCH_ID

        case .unavailable:
            return .UNAVAILABLE
        }
    }

    /// 要求一次本機驗證
    ///
    /// - Parameter reason: 系統驗證對話框顯示的理由
    /// - Returns: 驗證結果
    /// - Throws: 呼叫端被取消時丟出 `CancellationError`
    func authenticate(reason: String) async throws -> SharedCapabilities.AuthenticationResult {
        let service = makeService()
        let result = await service.authenticate(reason)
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

// MARK: - Nested Types

extension SharedBiometricAuthenticator {

    /// 取用本機驗證服務
    ///
    /// - Returns: 目前使用的本機驗證服務
    typealias MakeService = @Sendable () -> BiometricAuthService
}
