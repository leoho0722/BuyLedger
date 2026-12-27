package com.leoho.buyledger.shared.capabilities

import com.leoho.buyledger.shared.coremodel.CurrencyCode
import com.leoho.buyledger.shared.coremodel.StoredValueEnum

/**
 * 介面語言偏好
 *
 * @property storedValue 偏好設定保存的字串
 */
public enum class PreferredLanguage(override val storedValue: String) : StoredValueEnum {

    /** 正體中文 */
    TRADITIONAL_CHINESE("traditionalChinese"),

    /** 英文 */
    ENGLISH("english"),
}

/**
 * 使用者的偏好設定
 *
 * @property language 介面語言
 * @property defaultCurrencyCode 新訂單的預設幣別代碼
 * @property monthlyProfitGoalTwd 每月淨獲利目標 (新台幣)，正規化十進位字串；`0` 代表未設定
 * @property isAiSummaryEnabled 是否啟用 AI 商品明細總結
 * @property aiSummaryProviderId AI 摘要供應商代碼，對應 [AiSummaryProviderOption.id]
 * @property aiSummaryModel 使用者選擇的 AI 摘要模型，`null` 代表跟隨預設；實際使用的模型由 [AiModelSelection] 決定
 * @property isBiometricUnlockEnabled 是否啟用 App 鎖定
 * @property telemetryConsent 是否同意收集使用情形、當機與執行速度的紀錄
 */
public data class Preferences(
    val language: PreferredLanguage,
    val defaultCurrencyCode: String,
    val monthlyProfitGoalTwd: String,
    val isAiSummaryEnabled: Boolean,
    val aiSummaryProviderId: String,
    val aiSummaryModel: String?,
    val isBiometricUnlockEnabled: Boolean,
    val telemetryConsent: TelemetryConsent,
) {

    /** 預設的偏好 */
    public companion object {

        /** 使用者還沒改過任何設定時的值 */
        public val defaults: Preferences = Preferences(
            language = PreferredLanguage.TRADITIONAL_CHINESE,
            defaultCurrencyCode = CurrencyCode.TWD.storedValue,
            monthlyProfitGoalTwd = "80000",
            isAiSummaryEnabled = false,
            aiSummaryProviderId = AiSummaryProviderOption.defaultOption.id,
            aiSummaryModel = null,
            isBiometricUnlockEnabled = false,
            telemetryConsent = TelemetryConsent.UNDECIDED,
        )
    }
}
