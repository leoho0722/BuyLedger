//
//  AppLanguageSetting.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import Observation

/// App 目前選用的介面語言，由 App 進入點建立一次，所有視窗共用
@MainActor
@Observable
final class AppLanguageSetting {

    // MARK: - Properties

    /// 目前選用的語言
    private(set) var language: AppLanguage

    // MARK: - Init

    /// 以啟動時讀到的偏好建立
    ///
    /// - Parameter language: 已儲存的語言偏好
    init(language: AppLanguage) {
        self.language = language
    }
}

// MARK: - Internal Method

extension AppLanguageSetting {

    /// 使用者在設定頁改了偏好
    ///
    /// - Parameter preferences: 修改後的完整偏好
    func preferencesChanged(_ preferences: SettingsSnapshot) {
        guard language != preferences.language else {
            return
        }
        language = preferences.language
    }
}
