package com.leoho.buyledger.ui.designsystem

import androidx.compose.foundation.layout.padding
import androidx.compose.material3.Text
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableFloatStateOf
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.semantics.SemanticsProperties
import androidx.compose.ui.test.DeviceConfigurationOverride
import androidx.compose.ui.test.FontScale
import androidx.compose.ui.test.SemanticsMatcher
import androidx.compose.ui.test.assert
import androidx.compose.ui.test.assertIsDisplayed
import androidx.compose.ui.test.hasClickAction
import androidx.compose.ui.test.hasContentDescription
import androidx.compose.ui.test.junit4.v2.createEmptyComposeRule
import androidx.compose.ui.test.onNodeWithText
import com.leoho.buyledger.R
import org.junit.Rule
import kotlin.test.Test
import kotlin.test.assertTrue

/** 測試畫面的標題列 */
class BLScreenTest {

    /** 讀取畫面內容的規則 */
    @get:Rule(order = 0)
    val composeRule = createEmptyComposeRule()

    /** 顯示畫面的規則 */
    @get:Rule(order = 1)
    val component = ComponentRule(composeRule)

    // spectra-scenario: material-and-bar-treatment / The title bar of a screen on Android
    /** 驗證字級放大後標題列變高，標題完整顯示在內容上方，返回與動作都看得到 */
    @Test
    fun title_大字級_標題列變高且標題與動作看得到() {
        // Given
        var fontScale by mutableFloatStateOf(1f)
        val screen = component.show {
            DeviceConfigurationOverride(DeviceConfigurationOverride.FontScale(fontScale)) {
                BLScreen(
                    title = TITLE,
                    leading = BLScreenLeading.Back {},
                    actions = { BLPlainButton(ACTION_LABEL, onClick = {}) },
                ) { padding -> Text(CONTENT, Modifier.padding(padding)) }
            }
        }
        screen.waitForText(TITLE)
        val standardContentTop = screen.bounds(CONTENT).top

        // When
        screen.onMain { fontScale = LARGE_FONT_SCALE }
        composeRule.waitForIdle()

        // Then
        assertTrue(screen.bounds(CONTENT).top > standardContentTop, "標題列沒有變高")
        screen.assertNotTruncated(TITLE)
        screen.assertNotTruncated(ACTION_LABEL)
        composeRule
            .onNode(hasContentDescription(screen.string(R.string.action_back)) and hasClickAction())
            .assertIsDisplayed()
        assertTrue(screen.bounds(TITLE).bottom <= screen.bounds(CONTENT).top, "標題超出標題列")
    }

    /** 驗證字級放大後，標題列的標題仍是 TalkBack 的標題 */
    @Test
    fun title_大字級_朗讀成標題() {
        // Given／When
        component.show(fontScale = LARGE_FONT_SCALE) { BLScreen(title = TITLE) {} }

        // Then
        composeRule.onNodeWithText(TITLE).assert(SemanticsMatcher.keyIsDefined(SemanticsProperties.Heading))
    }

    /** 測試共用的文字與字級 */
    private companion object {

        /** 長度足以在手機的大字級換行的標題，高度沒有跟著變高時會被裁切 */
        const val TITLE = "東京五月團訂單對帳"

        /** 標題列右側按鈕的文字 */
        const val ACTION_LABEL = "儲存"

        /** 畫面的內容 */
        const val CONTENT = "訂單內容"

        /** 系統設定最大的字級倍率 */
        const val LARGE_FONT_SCALE = 2f
    }
}
