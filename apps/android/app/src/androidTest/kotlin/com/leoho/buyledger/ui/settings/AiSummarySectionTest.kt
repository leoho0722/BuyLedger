package com.leoho.buyledger.ui.settings

import androidx.compose.ui.test.assertIsDisplayed
import androidx.compose.ui.test.hasText
import androidx.compose.ui.test.junit4.v2.createEmptyComposeRule
import com.leoho.buyledger.R
import com.leoho.buyledger.ui.designsystem.ComponentRule
import kotlin.test.Test
import org.junit.Rule

/** 測試設定頁的 AI 摘要設定還沒讀完時顯示的內容 */
class AiSummarySectionTest {

    /** 讀取畫面內容的規則 */
    @get:Rule(order = 0)
    val composeRule = createEmptyComposeRule()

    /** 顯示設定的畫面 */
    @get:Rule(order = 1)
    val component = ComponentRule(composeRule)

    /** 驗證還沒讀到使用誰的金鑰時，「API 金鑰」一列顯示「—」，和其他沒有資料的地方相同 */
    @Test
    fun aiKeyRow_還沒讀到使用誰的金鑰_顯示沒有資料() {
        // Given／When
        val screen = component.show {
            AiSummarySection(
                state = previewSettingsState(aiKeySource = null),
                onIntent = {},
                onChooseModel = {},
                onEditKey = {},
            )
        }

        // Then
        val label = screen.string(R.string.settings_preference_label_ai_key)
        composeRule.onNode(hasText(label) and hasText("—")).assertIsDisplayed()
    }
}
