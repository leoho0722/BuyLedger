package com.leoho.buyledger.shared.presentation.settings

import com.leoho.buyledger.shared.capabilities.AiMenuModel
import com.leoho.buyledger.shared.capabilities.AiMenuProvider
import com.leoho.buyledger.shared.capabilities.AiModelMenu
import com.leoho.buyledger.shared.capabilities.AiModelSelection
import com.leoho.buyledger.shared.capabilities.AiSummaryProviderOption
import com.leoho.buyledger.shared.capabilities.BiometryKind
import com.leoho.buyledger.shared.capabilities.Preferences
import com.leoho.buyledger.shared.capabilities.provider

/**
 * 設定頁的狀態
 *
 * @property preferences 畫面目前的設定：使用者的修改立刻反映，沒有寫入中的修改時以保存的內容為準
 * @property availableCurrencyCodes 可以選為預設幣別的代碼，依選單顯示的順序
 * @property biometryKind 建立設定頁當時裝置支援的生物辨識種類
 * @property alert 要顯示的說明；沒有時為 `null`
 * @property appVersion 平台提供的 App 版本與建置號
 * @property showsMigrationStatusEntry 是否顯示資料遷移狀態頁的入口
 * @property aiModelMenu 上次收到的 AI 模型選單；從未收到時為 `null`，畫面讀 [aiModel] 與 [aiModelOptions]
 * @property isAiModelMenuLoading 是否正在取得選單，畫面讀 [aiModelOptions]
 * @property allowsCustomAiModel 是否可以自行輸入選單以外的模型
 * @property aiKeySource AI 摘要目前使用誰的金鑰；還沒讀完時為 `null`
 * @property aiKeyEditor 自填金鑰的輸入畫面；沒有開啟時為 `null`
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
    internal val aiModelMenu: AiModelMenu?,
    internal val isAiModelMenuLoading: Boolean,
    val allowsCustomAiModel: Boolean,
    val aiKeySource: AiKeySource?,
    val aiKeyEditor: AiKeyEditor?,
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
     * @param aiModelMenu 上次收到的 AI 模型選單；從未收到時為 `null`
     * @param isAiModelMenuLoading 是否正在取得選單
     * @param allowsCustomAiModel 是否可以自行輸入選單以外的模型
     * @param aiKeySource AI 摘要目前使用誰的金鑰；還沒讀完時為 `null`
     * @param aiKeyEditor 自填金鑰的輸入畫面；沒有開啟時為 `null`
     */
    public constructor(
        preferences: Preferences,
        availableCurrencyCodes: List<String>,
        biometryKind: BiometryKind,
        alert: SettingsAlert?,
        appVersion: String,
        showsMigrationStatusEntry: Boolean,
        aiModelMenu: AiModelMenu?,
        isAiModelMenuLoading: Boolean,
        allowsCustomAiModel: Boolean,
        aiKeySource: AiKeySource?,
        aiKeyEditor: AiKeyEditor?,
    ) : this(
        preferences,
        availableCurrencyCodes,
        biometryKind,
        alert,
        appVersion,
        showsMigrationStatusEntry,
        aiModelMenu,
        isAiModelMenuLoading,
        allowsCustomAiModel,
        aiKeySource,
        aiKeyEditor,
        pendingWriteCount = 0,
    )

    /** AI 摘要目前使用的模型；選單沒有這個模型時，顯示名稱就是代碼 */
    public val aiModel: AiMenuModel
        get() {
            val id = AiModelSelection(allowsCustomAiModel)
                .modelInUse(preferences.aiSummaryProviderId, preferences.aiSummaryModel, aiModelMenu)
            return menuProvider?.models?.firstOrNull { it.id == id } ?: AiMenuModel(id, name = id)
        }

    /** 可以選擇的 AI 摘要模型 */
    public val aiModelOptions: AiModelOptions
        get() {
            val provider = menuProvider
            return when {
                provider != null -> AiModelOptions.Available(provider.models)
                isAiModelMenuLoading -> AiModelOptions.Loading
                else -> AiModelOptions.Unavailable
            }
        }

    /** 能不能清除自填的金鑰；存過自己的才能清除 */
    public val canClearAiKey: Boolean
        get() = aiKeySource == AiKeySource.OWN

    /** 自填金鑰的儲存或清除正在進行 */
    internal val isWritingAiKey: Boolean
        get() = aiKeyEditor?.isWriting == true

    /** 目前 AI 摘要的供應商 */
    internal val provider: AiSummaryProviderOption
        get() = AiSummaryProviderOption.find(preferences.aiSummaryProviderId) ?: AiSummaryProviderOption.defaultOption

    /** 目前供應商在選單中的內容；選單沒有它或從未收到選單時為 `null` */
    private val menuProvider: AiMenuProvider?
        get() = aiModelMenu?.provider(preferences.aiSummaryProviderId)
}

/** 可以選擇的 AI 摘要模型 */
public sealed interface AiModelOptions {

    /** 沒有選單可以使用，正在取得 */
    public data object Loading : AiModelOptions

    /** 沒有選單可以使用，要提供重試 */
    public data object Unavailable : AiModelOptions

    /**
     * 後端提供的模型；正在更新或更新失敗時是上次收到的
     *
     * @property models 模型，依顯示的順序
     */
    public data class Available(val models: List<AiMenuModel>) : AiModelOptions
}

/** 無法啟用 App 鎖定時的說明 */
public enum class SettingsAlert {

    /** 驗證失敗或取消 */
    AUTHENTICATION_FAILED,

    /** 裝置沒有設定螢幕鎖定，不能驗證 */
    SCREEN_LOCK_MISSING,
}
