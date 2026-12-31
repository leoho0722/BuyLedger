//
//  SettingsService.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/9/27.
//

import Foundation

/// 讀取與儲存使用者設定快照，供 App 啟動、設定畫面與 AI 摘要共用
///
/// `init(userDefaultsStore:)` 建立正式實作
struct SettingsService: Sendable {

    // MARK: - Properties

    /// 讀取目前的設定快照
    ///
    /// - Returns: 各項設定的目前值；未曾儲存的項目為預設值
    var load: Load

    /// 將設定快照寫回偏好儲存
    ///
    /// - Parameter snapshot: 要儲存的設定快照
    var save: Save
}

// MARK: - Init

extension SettingsService {

    /// 建立正式實作，透過 `UserDefaultsStore` 讀寫使用者設定
    ///
    /// - Parameter userDefaultsStore: 保存設定的偏好儲存
    init(userDefaultsStore: any UserDefaultsStoreProtocol) {
        self.init(
            load: {
                let defaults = SettingsSnapshot()
                let language = AppLanguage(
                    storedValue: userDefaultsStore.string(forKey: Key.language.rawValue)
                )
                let storedCurrency = userDefaultsStore
                    .string(forKey: Key.defaultCurrency.rawValue) ?? ""
                let defaultCurrency: CurrencyCode = storedCurrency.isEmpty
                    ? .twd
                    : CurrencyCode(rawValue: storedCurrency)
                let monthlyProfitGoalTWD: Decimal
                if userDefaultsStore.hasValue(forKey: Key.monthlyProfitGoalTWD.rawValue) {
                    monthlyProfitGoalTWD = Decimal(
                        userDefaultsStore.double(forKey: Key.monthlyProfitGoalTWD.rawValue)
                    )
                } else {
                    monthlyProfitGoalTWD = defaults.monthlyProfitGoalTWD
                }
                let isAISummaryEnabled = userDefaultsStore.bool(
                    forKey: Key.isAISummaryEnabled.rawValue
                )
                let aiSummaryProvider: AISummaryProvider
                let aiSummaryModel: String
                if let storedProvider = userDefaultsStore
                    .string(forKey: Key.aiSummaryProvider.rawValue),
                   let provider = AISummaryProvider(rawValue: storedProvider) {
                    aiSummaryProvider = provider
                    let storedModel = userDefaultsStore
                        .string(forKey: Key.aiSummaryModel.rawValue) ?? ""
                    aiSummaryModel = storedModel.isEmpty ? provider.defaultModel : storedModel
                } else {
                    aiSummaryProvider = defaults.aiSummaryProvider
                    aiSummaryModel = defaults.aiSummaryModel
                }
                let isAppLockEnabled = userDefaultsStore.bool(
                    forKey: Key.isAppLockEnabled.rawValue
                )

                return SettingsSnapshot(
                    language: language,
                    defaultCurrency: defaultCurrency,
                    monthlyProfitGoalTWD: monthlyProfitGoalTWD,
                    isAISummaryEnabled: isAISummaryEnabled,
                    aiSummaryProvider: aiSummaryProvider,
                    aiSummaryModel: aiSummaryModel,
                    isAppLockEnabled: isAppLockEnabled,
                    telemetryConsent: TelemetryConsent(
                        storedValue: userDefaultsStore.string(forKey: Key.telemetryConsent.rawValue)
                    )
                )
            },
            save: { snapshot in
                userDefaultsStore.set(snapshot.language.rawValue, forKey: Key.language.rawValue)
                userDefaultsStore.set(
                    snapshot.defaultCurrency.rawValue,
                    forKey: Key.defaultCurrency.rawValue
                )
                userDefaultsStore.set(
                    NSDecimalNumber(decimal: snapshot.monthlyProfitGoalTWD).doubleValue,
                    forKey: Key.monthlyProfitGoalTWD.rawValue
                )
                userDefaultsStore.set(
                    snapshot.isAISummaryEnabled,
                    forKey: Key.isAISummaryEnabled.rawValue
                )
                userDefaultsStore.set(
                    snapshot.aiSummaryProvider.rawValue,
                    forKey: Key.aiSummaryProvider.rawValue
                )
                // 等於供應商預設模型時存空字串，讀取時跟隨供應商目前的預設模型
                let defaultModel = snapshot.aiSummaryProvider.defaultModel
                let modelToStore = snapshot.aiSummaryModel == defaultModel
                    ? ""
                    : snapshot.aiSummaryModel
                userDefaultsStore.set(modelToStore, forKey: Key.aiSummaryModel.rawValue)
                userDefaultsStore.set(
                    snapshot.isAppLockEnabled,
                    forKey: Key.isAppLockEnabled.rawValue
                )
                userDefaultsStore.set(
                    snapshot.telemetryConsent.rawValue,
                    forKey: Key.telemetryConsent.rawValue
                )
            }
        )
    }
}

// MARK: - Nested Types

extension SettingsService {

    /// `load` 的函式型別
    typealias Load = @Sendable () -> SettingsSnapshot

    /// `save` 的函式型別
    typealias Save = @Sendable (_ snapshot: SettingsSnapshot) -> Void

    /// `UserDefaults` 使用的設定 key
    private enum Key: String {

        /// App 介面語言偏好的 key
        case language = "settings.language"

        /// 預設幣別的 key
        case defaultCurrency = "settings.defaultCurrency"

        /// 月度淨獲利目標的 key
        case monthlyProfitGoalTWD = "settings.monthlyProfitGoalTwd"

        /// AI 摘要開關的 key
        case isAISummaryEnabled = "settings.useAiSummary"

        /// AI 摘要供應商的 key
        case aiSummaryProvider = "settings.aiSummaryProvider"

        /// AI 摘要模型名稱的 key
        case aiSummaryModel = "settings.aiSummaryModel"

        /// App 鎖定開關的 key，字串沿用舊名以讀到已保存的設定
        case isAppLockEnabled = "settings.isBiometricUnlockEnabled"

        /// 是否同意收集紀錄的 key
        case telemetryConsent = "settings.telemetryConsent"
    }
}

// MARK: - Computed Properties

#if DEBUG

extension SettingsService {

    /// Preview 使用預設設定；在正式 App 中誤用時偵錯版會立刻中止
    static var previewValue: Self {
        assert(
            RuntimeEnvironment().allowsPreviewStub,
            "SettingsService.previewValue 只能在 Preview、UI Test 或單元測試中使用"
        )
        return Self(
            load: { SettingsSnapshot() },
            save: { _ in }
        )
    }
}

#endif
