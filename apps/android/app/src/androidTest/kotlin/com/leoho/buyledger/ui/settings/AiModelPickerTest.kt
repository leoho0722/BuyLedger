package com.leoho.buyledger.ui.settings

import androidx.compose.ui.test.assertIsNotEnabled
import androidx.compose.ui.test.hasClickAction
import androidx.compose.ui.test.hasText
import androidx.compose.ui.test.junit4.v2.createEmptyComposeRule
import com.leoho.buyledger.R
import com.leoho.buyledger.shared.capabilities.AiModelMenu
import com.leoho.buyledger.testing.ScreenDriver
import com.leoho.buyledger.ui.designsystem.ComponentRule
import org.junit.Rule
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertTrue

/** 測試 AI 摘要模型的選擇器 */
class AiModelPickerTest {

    /** 讀取畫面內容的規則 */
    @get:Rule(order = 0)
    val composeRule = createEmptyComposeRule()

    /** 顯示選擇器的畫面 */
    @get:Rule(order = 1)
    val component = ComponentRule(composeRule)

    /** 依序記下選定的模型 */
    private val selectedModels = mutableListOf<String>()

    /** 自行輸入的按鈕 */
    private val ScreenDriver.customModelLabel: String
        get() = string(R.string.settings_preference_label_custom_model)

    /** 無法取得選單的說明 */
    private val ScreenDriver.unavailableText: String
        get() = string(R.string.settings_preference_message_ai_models_unavailable)

    /** 可以自行輸入的說明 */
    private val ScreenDriver.enterCustomText: String
        get() = string(R.string.settings_preference_message_enter_custom_model)

    // spectra-scenario: ai-order-summary / A custom model is available only in Debug
    /** 驗證不能自行輸入時只有選單的模型 */
    @Test
    fun open_不能自行輸入_只有選單的模型() {
        // When
        val screen = showPicker(allowsCustomModel = false)

        // Then
        val names = listOf("Claude Haiku 5.5", "Claude Sonnet 5.6", "Claude Opus 5.6")
        assertTrue(names.all(screen::isShown), "沒有列出全部模型：${screen.texts}")
        assertFalse(screen.isShown(screen.customModelLabel))
    }

    // spectra-scenario: ai-order-summary / A custom model is available only in Debug
    /** 驗證可以自行輸入時，空白不能送出，送出的名稱沒有前後的空白 */
    @Test
    fun submit_自行輸入模型_回報去掉前後空白的名稱() {
        // Given
        val screen = showPicker(allowsCustomModel = true)
        screen.click(screen.customModelLabel)
        val fieldLabel = screen.string(R.string.settings_preference_message_model_name_for)
        val submitLabel = screen.string(R.string.orders_list_button_add)
        screen.type(fieldLabel, "  ")
        composeRule.onNode(hasText(submitLabel) and hasClickAction()).assertIsNotEnabled()

        // When
        screen.type(fieldLabel, "custom-model ")
        screen.click(submitLabel)

        // Then
        assertEquals(listOf("custom-model"), selectedModels)
    }

    /** 驗證沒有可以選擇的模型而且不能自行輸入時，說明無法取得選單 */
    @Test
    fun open_沒有模型而且不能自行輸入_說明無法取得() {
        // When
        val screen = showPicker(allowsCustomModel = false, menu = null)

        // Then
        assertTrue(screen.isShown(screen.unavailableText), "沒有說明：${screen.texts}")
        assertFalse(screen.isShown(screen.enterCustomText))
    }

    /** 驗證沒有可以選擇的模型但可以自行輸入時，說明可以自行輸入 */
    @Test
    fun open_沒有模型但可以自行輸入_說明自行輸入() {
        // When
        val screen = showPicker(allowsCustomModel = true, menu = null)

        // Then
        assertTrue(screen.isShown(screen.enterCustomText), "沒有說明：${screen.texts}")
        assertFalse(screen.isShown(screen.unavailableText))
    }

    /**
     * 顯示選擇器
     *
     * @param allowsCustomModel 是否可以自行輸入
     * @param menu 後端的模型選單；從未收到時為 `null`
     * @return 操作畫面的物件
     */
    private fun showPicker(allowsCustomModel: Boolean, menu: AiModelMenu? = previewAiModelMenu): ScreenDriver {
        val screen = component.show {
            AiModelPicker(
                state = previewSettingsState(menu, allowsCustomAiModel = allowsCustomModel),
                onSelect = selectedModels::add,
                onDismissRequest = {},
            )
        }
        screen.waitForSheet(screen.string(R.string.settings_preference_label_select_ai_model))
        return screen
    }
}
