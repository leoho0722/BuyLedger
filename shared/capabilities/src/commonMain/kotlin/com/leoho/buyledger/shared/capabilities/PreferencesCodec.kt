package com.leoho.buyledger.shared.capabilities

import com.leoho.buyledger.shared.coremodel.CanonicalDecimal

/** 偏好設定在鍵值儲存中的鍵名、格式與預設值 */
public object PreferencesCodec {

    /** 介面語言的鍵 */
    public const val LANGUAGE_KEY: String = "settings.language"

    /** 預設幣別的鍵 */
    public const val DEFAULT_CURRENCY_KEY: String = "settings.defaultCurrency"

    /** 每月淨獲利目標的鍵，以浮點數保存 */
    public const val MONTHLY_PROFIT_GOAL_KEY: String = "settings.monthlyProfitGoalTwd"

    /** AI 摘要開關的鍵 */
    public const val AI_SUMMARY_ENABLED_KEY: String = "settings.useAiSummary"

    /** AI 摘要供應商的鍵 */
    public const val AI_SUMMARY_PROVIDER_KEY: String = "settings.aiSummaryProvider"

    /** AI 摘要模型的鍵；空字串代表跟隨供應商的預設模型 */
    public const val AI_SUMMARY_MODEL_KEY: String = "settings.aiSummaryModel"

    /** App 鎖定開關的鍵 */
    public const val BIOMETRIC_UNLOCK_KEY: String = "settings.isBiometricUnlockEnabled"

    /**
     * 讀出目前的偏好
     *
     * 沒有值或認不得的內容使用 [Preferences.defaults]；沒有供應商或認不得時，已保存的模型也不採用
     *
     * @param storage 平台的鍵值儲存
     * @return 目前的偏好
     */
    public fun read(storage: PreferenceStorage): Preferences {
        val storedProvider = storage.string(AI_SUMMARY_PROVIDER_KEY)?.let { AiSummaryProviderOption.find(it) }
        val storedModel = storedProvider?.let { storage.string(AI_SUMMARY_MODEL_KEY) }.orEmpty()
        val provider = storedProvider ?: AiSummaryProviderOption.defaultOption
        val storedLanguage = storage.string(LANGUAGE_KEY)

        return Preferences(
            language = PreferredLanguage.entries.firstOrNull { it.storedValue == storedLanguage }
                ?: Preferences.defaults.language,
            defaultCurrencyCode = storage.string(DEFAULT_CURRENCY_KEY).orEmpty()
                .ifEmpty { Preferences.defaults.defaultCurrencyCode },
            monthlyProfitGoalTwd = readMonthlyProfitGoal(storage),
            isAiSummaryEnabled = storage.boolean(AI_SUMMARY_ENABLED_KEY),
            aiSummaryProviderId = provider.id,
            aiSummaryModel = storedModel.ifEmpty { provider.defaultModel },
            isBiometricUnlockEnabled = storage.boolean(BIOMETRIC_UNLOCK_KEY),
        )
    }

    /**
     * 保存整份偏好
     *
     * 模型等於供應商的預設模型時保存空字串；月目標不是正規化十進位字串時不寫入，保留原本的值
     *
     * @param preferences 要保存的偏好
     * @param storage 平台的鍵值儲存
     */
    public fun write(preferences: Preferences, storage: PreferenceStorage) {
        storage.setString(LANGUAGE_KEY, preferences.language.storedValue)
        storage.setString(DEFAULT_CURRENCY_KEY, preferences.defaultCurrencyCode)
        if (CanonicalDecimal.parse(preferences.monthlyProfitGoalTwd) != null) {
            val goal = SwiftDecimalConversion.doubleValue(preferences.monthlyProfitGoalTwd)
            storage.setDouble(MONTHLY_PROFIT_GOAL_KEY, goal)
        }
        storage.setBoolean(AI_SUMMARY_ENABLED_KEY, preferences.isAiSummaryEnabled)
        storage.setString(AI_SUMMARY_PROVIDER_KEY, preferences.aiSummaryProviderId)
        val defaultModel = AiSummaryProviderOption.find(preferences.aiSummaryProviderId)?.defaultModel
        val modelToStore = if (preferences.aiSummaryModel == defaultModel) "" else preferences.aiSummaryModel
        storage.setString(AI_SUMMARY_MODEL_KEY, modelToStore)
        storage.setBoolean(BIOMETRIC_UNLOCK_KEY, preferences.isBiometricUnlockEnabled)
    }

    /**
     * 讀出月目標並轉成十進位字串
     *
     * 以 Swift 的算法轉換，結果和 iOS 讀出同一個保存值時相同，見 [SwiftDecimalConversion]
     *
     * @param storage 平台的鍵值儲存
     * @return 正規化十進位字串；沒有值、不是有限的數字或超過十進位字串的位數上限時是預設值
     */
    private fun readMonthlyProfitGoal(storage: PreferenceStorage): String {
        val fallback = Preferences.defaults.monthlyProfitGoalTwd
        if (!storage.hasValue(MONTHLY_PROFIT_GOAL_KEY)) return fallback

        val value = storage.double(MONTHLY_PROFIT_GOAL_KEY)
        if (!value.isFinite()) return fallback

        val text = SwiftDecimalConversion.decimalText(value)
        return if (CanonicalDecimal.parse(text) == null) fallback else text
    }
}
