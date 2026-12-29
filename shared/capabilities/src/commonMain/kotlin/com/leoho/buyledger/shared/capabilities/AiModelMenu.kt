package com.leoho.buyledger.shared.capabilities

import kotlinx.serialization.Serializable
import kotlinx.serialization.json.Json

/**
 * 後端提供的模型選單
 *
 * @property providers 全部供應商，依顯示的順序，包含這個版本不支援的
 */
public data class AiModelMenu(val providers: List<AiMenuProvider>)

/**
 * 找出選單中的一個供應商
 *
 * 寫成擴充函式才不會匯出給 Swift：平台只顯示狀態推導好的模型
 *
 * @receiver 後端提供的選單
 * @param id 供應商代碼
 * @return 選單中的供應商；後端不再提供時為 `null`
 */
public fun AiModelMenu.provider(id: String): AiMenuProvider? = providers.firstOrNull { it.id == id }

/**
 * 保存在裝置上的選單
 *
 * @property receivedAtEpochMillis 收到選單的時刻，Unix 毫秒
 * @property providers 選單的全部供應商
 */
@Serializable
internal data class AiModelMenuRecord(val receivedAtEpochMillis: Long, val providers: List<ProviderRecord>) {

    /**
     * 保存的供應商
     *
     * @property id 供應商代碼
     * @property defaultModel 預設的模型代碼
     * @property models 可以選擇的模型
     */
    @Serializable
    data class ProviderRecord(
        val id: String,
        val defaultModel: String,
        val models: List<ModelRecord>,
    )

    /**
     * 保存的模型
     *
     * @property id 模型代碼
     * @property name 顯示名稱
     */
    @Serializable
    data class ModelRecord(val id: String, val name: String)

    /**
     * 轉回選單
     *
     * @return 內容相同的選單
     */
    fun toMenu(): AiModelMenu = AiModelMenu(
        providers.map { provider ->
            AiMenuProvider(provider.id, provider.defaultModel, provider.models.map { AiMenuModel(it.id, it.name) })
        },
    )

    /**
     * 轉成保存的文字
     *
     * @return JSON
     */
    fun encoded(): String = Json.encodeToString(serializer(), this)

    /** 保存格式的讀取與建立 */
    companion object {

        /**
         * 由選單建立
         *
         * @param menu 選單
         * @param receivedAtEpochMillis 收到選單的時刻，Unix 毫秒
         * @return 保存的格式
         */
        fun from(menu: AiModelMenu, receivedAtEpochMillis: Long): AiModelMenuRecord = AiModelMenuRecord(
            receivedAtEpochMillis,
            menu.providers.map { provider ->
                ProviderRecord(provider.id, provider.defaultModel, provider.models.map { ModelRecord(it.id, it.name) })
            },
        )

        /**
         * 讀回 [encoded] 的內容
         *
         * @param text 保存的文字
         * @return 保存的選單；讀不懂時為 `null`，當作從未取得
         */
        fun decode(text: String): AiModelMenuRecord? = try {
            Json.decodeFromString(serializer(), text)
        } catch (_: IllegalArgumentException) {
            // `SerializationException` 也是 `IllegalArgumentException`
            null
        }
    }
}
