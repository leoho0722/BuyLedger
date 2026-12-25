//
//  SettingsSnapshot+SharedCapabilities.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedCapabilities

// MARK: - Init

extension SettingsSnapshot {

    /// 由共用模組的偏好建立，讓仍使用 TCA 的功能讀到同一份設定
    ///
    /// 讀不懂的欄位使用預設值，月度目標不當成 0；供應商讀不懂時模型也使用預設值，兩者才會成對
    ///
    /// - Parameters:
    ///   - preferences: 共用模組的偏好
    ///   - reader: 讀取以字串交出的值
    @MainActor
    init(_ preferences: SharedCapabilities.Preferences, reader: SharedFieldReader) {
        let monthlyProfitGoalTWD = reader.decimal(
            preferences.monthlyProfitGoalTwd,
            field: "monthlyProfitGoalTwd"
        )
        let aiSummaryProvider: AISummaryProvider
        let aiSummaryModel: String
        if let provider = AISummaryProvider(rawValue: preferences.aiSummaryProviderId) {
            aiSummaryProvider = provider
            aiSummaryModel = preferences.aiSummaryModel
        } else {
            aiSummaryProvider = .default
            aiSummaryModel = AISummaryProvider.default.defaultModel
            reader.reportUnreadable("aiSummaryProviderId")
        }
        self.init(
            language: AppLanguage(preferences.language),
            defaultCurrency: CurrencyCode(rawValue: preferences.defaultCurrencyCode),
            monthlyProfitGoalTWD: monthlyProfitGoalTWD ?? Self.default.monthlyProfitGoalTWD,
            isAISummaryEnabled: preferences.isAiSummaryEnabled,
            aiSummaryProvider: aiSummaryProvider,
            aiSummaryModel: aiSummaryModel,
            isBiometricUnlockEnabled: preferences.isBiometricUnlockEnabled
        )
    }
}
