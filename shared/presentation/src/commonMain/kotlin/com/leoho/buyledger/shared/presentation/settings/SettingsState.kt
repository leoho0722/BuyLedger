package com.leoho.buyledger.shared.presentation.settings

import com.leoho.buyledger.shared.capabilities.AiSummaryProviderOption
import com.leoho.buyledger.shared.capabilities.BiometryKind
import com.leoho.buyledger.shared.capabilities.Preferences

/**
 * 設定頁的狀態
 *
 * @property preferences 畫面目前的設定：使用者的修改立刻反映，沒有寫入中的修改時以保存的內容為準
 * @property availableCurrencyCodes 可以選為預設幣別的代碼，依選單顯示的順序
 * @property biometryKind 建立設定頁當時裝置支援的生物辨識種類
 * @property alert 要顯示的說明；沒有時為 `null`
 * @property appVersion 平台提供的 App 版本與建置號
 * @property showsMigrationStatusEntry 是否顯示資料遷移狀態頁的入口
 * @property pendingWriteCount 還沒完成的寫入數，大於 0 時不套用保存的設定；只給 reducer 使用
 */
@ConsistentCopyVisibility
public data class SettingsState internal constructor(
    val preferences: Preferences,
    val availableCurrencyCodes: List<String>,
    val biometryKind: BiometryKind,
    val alert: SettingsAlert?,
    val appVersion: String,
    val showsMigrationStatusEntry: Boolean,
    internal val pendingWriteCount: Int,
) {

    /**
     * 建立沒有寫入中的狀態，供平台的預覽與測試使用
     *
     * @param preferences 畫面的設定
     * @param availableCurrencyCodes 可以選為預設幣別的代碼
     * @param biometryKind 裝置支援的生物辨識種類
     * @param alert 要顯示的說明；沒有時為 `null`
     * @param appVersion App 版本與建置號
     * @param showsMigrationStatusEntry 是否顯示資料遷移狀態頁的入口
     */
    public constructor(
        preferences: Preferences,
        availableCurrencyCodes: List<String>,
        biometryKind: BiometryKind,
        alert: SettingsAlert?,
        appVersion: String,
        showsMigrationStatusEntry: Boolean,
    ) : this(
        preferences,
        availableCurrencyCodes,
        biometryKind,
        alert,
        appVersion,
        showsMigrationStatusEntry,
        pendingWriteCount = 0,
    )

    /** 目前 AI 摘要供應商的候選模型，依選單顯示的順序 */
    public val candidateModels: List<String>
        get() {
            val provider = AiSummaryProviderOption.find(preferences.aiSummaryProviderId)
            return (provider ?: AiSummaryProviderOption.defaultOption).candidateModels
        }
}

/** 無法啟用 App 鎖定時的說明 */
public enum class SettingsAlert {

    /** 驗證失敗或取消 */
    AUTHENTICATION_FAILED,

    /** 裝置目前不能進行本機驗證 */
    DEVICE_UNSUPPORTED,
}
