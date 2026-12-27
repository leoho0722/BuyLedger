package com.leoho.buyledger.shared.capabilities

import kotlin.test.Test
import kotlin.test.assertEquals

/** 測試 [AiModelSelection] 決定的模型與保存的內容 */
class AiModelSelectionTest {

    /** 預設是 Sonnet 的選單 */
    private val sonnetFirst = makeMenu("claude-sonnet-5-6", "claude-haiku-5-5")

    /** 預設是 Haiku 的選單 */
    private val haikuFirst = makeMenu("claude-haiku-5-5", "claude-sonnet-5-6")

    // spectra-scenario: ai-order-summary / A model saved before providers existed is not sent to the new provider
    // spectra-scenario: ai-order-summary / A model saved before providers existed is not sent to the new provider / the model a summary uses
    /** 驗證保存的供應商與模型、收到的選單與建置種類決定摘要使用的模型，而且不改寫保存的內容 */
    @Test
    fun modelInUse_保存的內容與選單的每種組合_使用對應的模型() {
        // Given
        val cases = listOf(
            ModelCase(null, null, menu = null, inRelease = "claude-sonnet-5-6"),
            ModelCase(null, "gemma4:31b-cloud", sonnetFirst, inRelease = "claude-sonnet-5-6"),
            ModelCase("anthropic", "", sonnetFirst, inRelease = "claude-sonnet-5-6"),
            ModelCase("anthropic", "", haikuFirst, inRelease = "claude-haiku-5-5"),
            ModelCase("anthropic", "claude-haiku-5-5", sonnetFirst, inRelease = "claude-haiku-5-5"),
            ModelCase("anthropic", "claude-haiku-5-5", menu = null, inRelease = "claude-haiku-5-5"),
            ModelCase(
                "anthropic",
                "claude-opus-5-5",
                sonnetFirst,
                inRelease = "claude-sonnet-5-6",
                inDebug = "claude-opus-5-5",
            ),
            ModelCase("retired-provider", "some-model", sonnetFirst, inRelease = "claude-sonnet-5-6"),
        )
        for (case in cases) {
            val storage = InMemoryPreferenceStorage(case.stored)

            // When
            val preferences = PreferencesCodec.read(storage)
            val models = listOf(false, true).map { allowsCustomModels ->
                AiModelSelection(allowsCustomModels)
                    .modelInUse(preferences.aiSummaryProviderId, preferences.aiSummaryModel, case.menu)
            }

            // Then
            assertEquals(listOf(case.inRelease, case.inDebug), models, "${case.stored}")
            assertEquals("anthropic", preferences.aiSummaryProviderId, "${case.stored}")
            assertEquals(case.stored, storage.values, "${case.stored}")
        }
    }

    // spectra-scenario: ai-order-summary / The backend offers a provider that this version does not support
    /** 驗證選單多出這個版本不支援的供應商時，只看選用的供應商自己的模型與預設 */
    @Test
    fun modelInUse_選單有不支援的供應商_不使用它的模型() {
        // Given
        val menu = AiModelMenu(
            listOf(makeProvider("other", "other-model", "claude-opus-5-5")) + sonnetFirst.providers,
        )
        val selection = AiModelSelection(allowsCustomModels = false)

        // When
        val models = listOf(null, "claude-haiku-5-5", "claude-opus-5-5")
            .map { selection.modelInUse("anthropic", it, menu) }

        // Then
        assertEquals(listOf("claude-sonnet-5-6", "claude-haiku-5-5", "claude-sonnet-5-6"), models)
    }

    // spectra-scenario: ai-order-summary / Saving settings writes the provider with the model
    // spectra-scenario: ai-order-summary / Saving settings writes the provider with the model / stored values after saving with the default model `claude-sonnet-5-6`
    /** 驗證選擇預設模型時保存空字串，其他模型保存名稱；有沒有收到選單都相同 */
    @Test
    fun choice_選擇預設與其他模型_只有預設保存空字串() {
        val cases = listOf("claude-sonnet-5-6" to "", "claude-haiku-5-5" to "claude-haiku-5-5")
        for (menu in listOf(sonnetFirst, null)) {
            for ((model, storedModel) in cases) {
                // Given
                val storage = InMemoryPreferenceStorage()
                val selection = AiModelSelection(allowsCustomModels = false)

                // When
                val chosen = selection.choice("anthropic", model, menu)
                PreferencesCodec.write(Preferences.defaults.copy(aiSummaryModel = chosen), storage)

                // Then
                assertEquals("anthropic", storage.values["settings.aiSummaryProvider"], model)
                assertEquals(storedModel, storage.values["settings.aiSummaryModel"], model)
            }
        }
    }

    /** 驗證預設以選單為準：選單的預設不是內建的預設時，選擇內建的預設也要保存名稱；空白當作跟隨預設 */
    @Test
    fun choice_選單的預設和內建的不同_以選單為準() {
        // Given
        val selection = AiModelSelection(allowsCustomModels = true)

        // When
        val choices = listOf("claude-haiku-5-5", "claude-sonnet-5-6", " ").map {
            selection.choice("anthropic", it, haikuFirst)
        }

        // Then
        assertEquals(listOf(null, "claude-sonnet-5-6", null), choices)
    }

    /**
     * 建立只有 Anthropic 的選單
     *
     * @param models 模型代碼，第一個是預設
     * @return 選單
     */
    private fun makeMenu(vararg models: String): AiModelMenu =
        AiModelMenu(listOf(makeProvider("anthropic", *models)))

    /**
     * 建立一個供應商
     *
     * @param id 供應商代碼
     * @param models 模型代碼，第一個是預設
     * @return 供應商
     */
    private fun makeProvider(id: String, vararg models: String): AiMenuProvider =
        AiMenuProvider(id, defaultModel = models.first(), models = models.map { AiMenuModel(it, "Example $it") })

    /**
     * 一種保存內容與選單的組合
     *
     * @param provider 保存的供應商；`null` 代表沒有保存過
     * @param model 保存的模型；`null` 代表沒有保存過
     * @property menu 上次收到的選單；從未收到時為 `null`
     * @property inRelease Release 使用的模型
     * @property inDebug Debug 使用的模型
     */
    private class ModelCase(
        provider: String?,
        model: String?,
        val menu: AiModelMenu?,
        val inRelease: String,
        val inDebug: String = inRelease,
    ) {

        /** 偏好儲存的內容；沒有寫入過的鍵不在裡面 */
        val stored: Map<String, Any> = buildMap {
            if (provider != null) put("settings.aiSummaryProvider", provider)
            if (model != null) put("settings.aiSummaryModel", model)
        }
    }
}
