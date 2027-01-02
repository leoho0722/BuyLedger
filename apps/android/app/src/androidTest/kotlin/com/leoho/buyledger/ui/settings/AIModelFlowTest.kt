package com.leoho.buyledger.ui.settings

import androidx.compose.ui.test.SemanticsNodeInteraction
import androidx.compose.ui.test.assert
import androidx.compose.ui.test.assertHasClickAction
import androidx.compose.ui.test.assertHasNoClickAction
import androidx.compose.ui.test.hasStateDescription
import androidx.compose.ui.test.hasText
import androidx.compose.ui.test.junit4.v2.createEmptyComposeRule
import com.leoho.buyledger.R
import com.leoho.buyledger.shared.capabilities.PreferencesCodec
import com.leoho.buyledger.shared.debugsupport.SeedProfile
import com.leoho.buyledger.testing.MockAISummaryGenerator
import com.leoho.buyledger.testing.MockBackendAI
import com.leoho.buyledger.testing.ScreenDriver
import com.leoho.buyledger.testing.SeedFixtures
import com.leoho.buyledger.testing.SeededAppRule
import com.leoho.buyledger.testing.TestGate
import com.leoho.buyledger.testing.openOrders
import com.leoho.buyledger.testing.openSettings
import com.leoho.buyledger.ui.components.BLTestTags
import org.junit.Rule
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse

/** 測試在設定頁選擇 AI 摘要的模型，以及還沒取得選單時的說明與重試 */
class AIModelFlowTest {

    /** 讀取畫面內容的規則 */
    @get:Rule(order = 0)
    val composeRule = createEmptyComposeRule()

    /** 有種子資料的 App */
    @get:Rule(order = 1)
    val app = SeededAppRule(composeRule, "AIModelFlowTest")

    /** 從未取得選單的說明 */
    private val ScreenDriver.unavailableText: String
        get() = string(R.string.settings_preference_message_ai_models_unavailable)

    // spectra-scenario: android-app / Choosing a model on Android
    // spectra-scenario: ai-order-summary / Choosing a model from the backend menu
    /** 驗證選擇預設以外的模型後設定頁顯示它的名稱，重新開啟 App 仍保留，摘要也使用它 */
    @Test
    fun selectModel_選擇Haiku_重新開啟後保留而且摘要使用它() {
        // Given
        val generator = MockAISummaryGenerator()
        val screen = app.launch(
            SeedProfile.FULL_ORDERS,
            preferences = mapOf(PreferencesCodec.AI_SUMMARY_ENABLED_KEY to true),
            aiSummary = generator,
        )
        screen.openSettings()
        screen.waitForText("Claude Sonnet 5.6")

        // When
        screen.scrollAndClick(screen.string(R.string.orders_general_label_model))
        val pickerTitle = screen.string(R.string.settings_preference_label_select_ai_model)
        screen.waitForSheet(pickerTitle)
        screen.click("Claude Haiku 5.5")
        screen.waitUntilSheetClosed(pickerTitle)
        modelRow(screen).assert(hasText("Claude Haiku 5.5"))
        val reopened = app.reopen()
        reopened.openSettings()
        reopened.waitForText("Claude Haiku 5.5")
        reopened.openOrders()
        reopened.scrollListToTag(BLTestTags.order(SeedFixtures.Orders.FULL_LATEST))
        reopened.clickDescription(reopened.string(R.string.orders_detail_label_more_actions))
        reopened.click(reopened.string(R.string.orders_list_label_ai_summary))
        reopened.waitForText(R.string.ai_summary_message_content_generated_ai)

        // Then
        assertEquals(listOf("claude-haiku-5-5"), generator.requests.map { it.model })
    }

    // spectra-scenario: ai-order-summary / The menu has never been received
    /** 驗證從未取得選單時顯示目前的模型與說明，不能選擇；重試取得之後就能選擇 */
    @Test
    fun retry_從未取得選單_取得之後可以選擇() {
        // Given
        val backend = MockBackendAI(isMenuReachable = false)
        val screen = app.launch(SeedProfile.EMPTY, backendAI = backend)
        screen.openSettings()
        screen.waitForText(screen.unavailableText)
        modelRow(screen).assert(hasText("claude-sonnet-5-6")).assertHasNoClickAction()

        // When
        backend.isMenuReachable = true
        screen.scrollAndClick(screen.string(R.string.common_action_button_retry))

        // Then
        screen.waitForText("Claude Sonnet 5.6")
        modelRow(screen).assertHasClickAction()
        assertFalse(screen.isShown(screen.unavailableText))
    }

    /** 驗證還沒收到選單時模型列說明正在載入而且不能點選，收到之後可以選擇 */
    @Test
    fun openSettings_選單還沒回應_說明載入中直到收到選單() {
        // Given
        val menuGate = TestGate().apply { hold() }
        val screen = app.launch(SeedProfile.EMPTY, backendAI = MockBackendAI(menuGate = menuGate))
        val isLoading = hasStateDescription(screen.string(R.string.common_action_label_loading))

        // When
        screen.openSettings()

        // Then
        screen.waitForText("claude-sonnet-5-6")
        modelRow(screen).assert(isLoading).assertHasNoClickAction()
        assertFalse(screen.isShown(screen.unavailableText))

        // When
        menuGate.release()

        // Then
        screen.waitForText("Claude Sonnet 5.6")
        modelRow(screen).assert(!isLoading).assertHasClickAction()
    }

    /**
     * 設定頁的模型列
     *
     * @param screen 顯示著設定的畫面
     * @return 朗讀成一個元素的整列
     */
    private fun modelRow(screen: ScreenDriver): SemanticsNodeInteraction =
        composeRule.onNode(hasText(screen.string(R.string.orders_general_label_model)))
}
