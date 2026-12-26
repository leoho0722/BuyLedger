//
//  SharedBiometricAuthenticatorTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedCapabilities
import Foundation
import Testing

@testable import BuyLedger

/// `SharedBiometricAuthenticator` 轉換驗證用途與本機驗證結果的單元測試
@Suite(.timeLimit(.minutes(1)))
struct SharedBiometricAuthenticatorTests {

    /// 驗證能不能驗證原樣交出
    @Test("能不能驗證原樣交出", arguments: [true, false])
    func isAvailable_服務回報_原樣交出(isAvailable: Bool) {
        // Given
        let authenticator = makeAuthenticator(isAvailable: isAvailable)

        // When
        let result = authenticator.isAvailable()

        // Then
        #expect(result == isAvailable)
    }

    /// 驗證三種生物辨識種類對應共用的種類
    @Test("生物辨識種類逐一對應")
    func biometryKind_每一種種類_對應() {
        // Given
        let kinds: [BiometricAuthService.BiometryKind] = [.faceID, .touchID, .unavailable]

        // When
        let results = kinds.map { makeAuthenticator(biometryKind: $0).biometryKind() }

        // Then
        #expect(results == [.FACE, .FINGERPRINT, .UNAVAILABLE])
    }

    /// 驗證三種驗證結果對應共用的結果
    ///
    /// - Throws: 驗證呼叫失敗時丟出錯誤
    @Test("驗證結果逐一對應")
    func authenticate_每一種結果_對應() async throws {
        // Given
        let outcomes: [BiometricAuthService.AuthenticationResult] = [
            .success, .failure, .cancelled,
        ]
        var results: [SharedCapabilities.AuthenticationResult] = []

        // When
        for outcome in outcomes {
            let authenticator = makeAuthenticator(authenticate: { _ in outcome })
            results.append(try await authenticator.authenticate(purpose: .UNLOCK_APP))
        }

        // Then
        #expect(results == [.SUCCESS, .FAILURE, .CANCELLED])
    }

    /// 驗證每個用途交給系統驗證的理由，依系統語言顯示
    ///
    /// - Parameter scenario: 驗證的用途、系統語言與預期的理由
    /// - Throws: 驗證呼叫失敗時丟出錯誤
    @Test("每個驗證用途換成系統語言的理由", arguments: PurposeScenario.allCases)
    func authenticate_每一種用途_交給服務對應的理由(scenario: PurposeScenario) async throws {
        // Given
        let reasons = LockedValue<[String]>([])
        let authenticator = makeAuthenticator(
            locale: scenario.locale,
            authenticate: { reason in
                reasons.withValue { $0.append(reason) }
                return .success
            }
        )

        // When
        _ = try await authenticator.authenticate(purpose: scenario.purpose)

        // Then
        #expect(reasons.value == [scenario.expectedReason])
    }

    /// 驗證呼叫端取消時返回取消錯誤，不把服務回報的取消當成驗證結果
    @Test("取消後返回取消錯誤")
    func authenticate_呼叫端取消_丟出取消錯誤() async {
        // Given
        let started = Signal()
        let authenticator = KotlinReference(
            makeAuthenticator(authenticate: { _ in
                started.send()
                try? await Signal().sleepUntilCancelled()  // 只等取消，結束原因不需要
                return .cancelled
            })
        )
        let task = Task { _ = try await authenticator.object.authenticate(purpose: .UNLOCK_APP) }
        await started.wait()

        // When
        task.cancel()

        // Then
        await #expect(throws: CancellationError.self) { try await task.value }
    }

    /// 驗證建立能力時不取用本機驗證服務
    @Test("建立時不取用本機驗證服務")
    func init_建立能力_不取用服務() {
        // Given
        let accessCount = LockedValue(0)

        // When
        _ = SharedBiometricAuthenticator(locale: Locale(identifier: "zh-Hant")) {
            accessCount.withValue { $0 += 1 }
            return BiometricAuthService.unset
        }

        // Then
        #expect(accessCount.value == 0)
    }
}

// MARK: - Nested Types

extension SharedBiometricAuthenticatorTests {

    /// 驗證用途與系統語言的組合
    enum PurposeScenario: CaseIterable, Sendable {

        /// 系統使用正體中文，解鎖 App
        case unlockInTraditionalChinese

        /// 系統使用英文，解鎖 App
        case unlockInEnglish

        /// 系統使用正體中文，開啟 App 鎖定
        case enableInTraditionalChinese

        /// 系統使用英文，開啟 App 鎖定
        case enableInEnglish

        /// 這個情境的驗證用途
        var purpose: SharedCapabilities.BiometricAuthenticationPurpose {
            switch self {
            case .unlockInTraditionalChinese, .unlockInEnglish:
                .UNLOCK_APP

            case .enableInTraditionalChinese, .enableInEnglish:
                .ENABLE_APP_LOCK
            }
        }

        /// 這個情境的系統語言
        var locale: Locale {
            switch self {
            case .unlockInTraditionalChinese, .enableInTraditionalChinese:
                Locale(identifier: "zh-Hant")

            case .unlockInEnglish, .enableInEnglish:
                Locale(identifier: "en")
            }
        }

        /// 預期系統驗證對話框顯示的理由
        var expectedReason: String {
            switch self {
            case .unlockInTraditionalChinese, .enableInTraditionalChinese:
                "驗證身份以解鎖 App"

            case .unlockInEnglish, .enableInEnglish:
                "Authenticate to unlock the app"
            }
        }
    }
}

// MARK: - Private Method

private extension SharedBiometricAuthenticatorTests {

    /// 以固定行為建立能力
    ///
    /// - Parameters:
    ///   - locale: 系統語言
    ///   - isAvailable: 服務回報能不能驗證
    ///   - biometryKind: 服務回報的生物辨識種類
    ///   - authenticate: 驗證的行為
    /// - Returns: 包住替身服務的能力
    func makeAuthenticator(
        locale: Locale = Locale(identifier: "zh-Hant"),
        isAvailable: Bool = true,
        biometryKind: BiometricAuthService.BiometryKind = .faceID,
        authenticate: @escaping BiometricAuthService.Authenticate = { _ in .success }
    ) -> SharedBiometricAuthenticator {
        let service = BiometricAuthService(
            isAvailable: { isAvailable },
            authenticate: authenticate,
            biometryType: { biometryKind }
        )
        return SharedBiometricAuthenticator(locale: locale) { service }
    }
}
