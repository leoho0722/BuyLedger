//
//  AppLanguageSettingTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import Testing

@testable import BuyLedger

/// `AppLanguageSetting` 的單元測試
@MainActor
struct AppLanguageSettingTests {

    /// 驗證偏好裡的語言改變時換成新的語言
    @Test("改變語言偏好時換成新的語言")
    func preferencesChanged_語言改變_換成新的語言() {
        // Given
        let setting = AppLanguageSetting(language: .traditionalChinese)
        var preferences = SettingsSnapshot.default
        preferences.language = .english

        // When
        setting.preferencesChanged(preferences)

        // Then
        #expect(setting.language == .english)
    }

    /// 驗證改變其他偏好時語言不變
    @Test("改變其他偏好時語言不變")
    func preferencesChanged_其他偏好改變_語言不變() {
        // Given
        let setting = AppLanguageSetting(language: .english)
        var preferences = SettingsSnapshot.default
        preferences.language = .english
        preferences.isBiometricUnlockEnabled = true

        // When
        setting.preferencesChanged(preferences)

        // Then
        #expect(setting.language == .english)
    }
}
