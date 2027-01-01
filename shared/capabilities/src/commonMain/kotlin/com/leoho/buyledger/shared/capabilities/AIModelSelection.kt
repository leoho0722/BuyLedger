package com.leoho.buyledger.shared.capabilities

/**
 * 決定 AI 摘要使用哪一個模型
 *
 * @property allowsCustomModels 是否使用選單以外的模型；只有 Debug 可以自行輸入，所以只有 Debug 是 `true`
 */
public class AIModelSelection(public val allowsCustomModels: Boolean) {

    /**
     * 摘要實際使用的模型
     *
     * 選擇的模型不在選單內時使用預設模型，不改寫選擇：後端重新開放那個模型時就會恢復
     *
     * @param providerId 供應商代碼
     * @param chosenModel 使用者選擇的模型；`null` 代表跟隨預設
     * @param menu 上次收到的選單；從未收到時為 `null`
     * @return 模型代碼
     */
    public fun modelInUse(
        providerId: String,
        chosenModel: String?,
        menu: AIModelMenu?,
    ): String {
        val provider = menu?.provider(providerId)
        val canUse = provider == null || allowsCustomModels || provider.models.any { it.id == chosenModel }
        return if (chosenModel != null && canUse) chosenModel else defaultModel(providerId, menu)
    }

    /**
     * 使用者選擇一個模型之後要保存的內容
     *
     * @param providerId 供應商代碼
     * @param model 使用者選擇或輸入的模型
     * @param menu 上次收到的選單；從未收到時為 `null`
     * @return 選擇的模型；空白或等於預設模型時為 `null`，之後預設模型改變時才會跟著改變
     */
    public fun choice(
        providerId: String,
        model: String,
        menu: AIModelMenu?,
    ): String? = model.takeUnless { it.isBlank() || it == defaultModel(providerId, menu) }

    /**
     * 跟隨預設時使用的模型
     *
     * @param providerId 供應商代碼
     * @param menu 上次收到的選單；從未收到時為 `null`
     * @return 選單的預設模型；選單沒有這個供應商時是內建的預設模型
     */
    private fun defaultModel(providerId: String, menu: AIModelMenu?): String = menu?.provider(providerId)?.defaultModel
        ?: (AISummaryProviderOption.find(providerId) ?: AISummaryProviderOption.defaultOption).defaultModel
}
