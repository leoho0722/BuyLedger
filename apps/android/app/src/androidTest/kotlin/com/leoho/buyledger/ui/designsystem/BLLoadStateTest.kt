package com.leoho.buyledger.ui.designsystem

import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.compose.ui.semantics.SemanticsProperties
import androidx.compose.ui.test.junit4.v2.createEmptyComposeRule
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.unit.dp
import com.leoho.buyledger.R
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertTrue
import org.junit.Rule

/** 測試讀取很久才出現的轉圈，以及讀取失敗與警告的重試 */
class BLLoadStateTest {

    /** 讀取畫面內容的規則 */
    @get:Rule(order = 0)
    val composeRule = createEmptyComposeRule()

    /** 顯示讀取狀態的畫面 */
    @get:Rule(order = 1)
    val component = ComponentRule(composeRule)

    /** 使用者重試的次數 */
    private var retryCount = 0

    /** 驗證轉圈在一秒後才出現 */
    @Test
    fun spinner_讀取超過一秒_才顯示轉圈() {
        // Given
        composeRule.mainClock.autoAdvance = false
        val screen = component.show { BLDelayedSpinner() }
        val loading = screen.string(R.string.common_action_label_loading)

        // When
        composeRule.mainClock.advanceTimeBy(900)
        val isShownBeforeDelay = screen.isDescribed(loading)
        composeRule.mainClock.advanceTimeBy(300)
        val isShownAfterDelay = screen.isDescribed(loading)

        // Then
        assertFalse(isShownBeforeDelay)
        assertTrue(isShownAfterDelay)
    }

    /** 驗證可以重試時有按鈕，不能重試時只有說明 */
    @Test
    fun failure_有沒有重試_顯示或省略按鈕() {
        // Given
        var canRetry by mutableStateOf(true)
        val screen = component.show {
            BLCenteredContent(PaddingValues(0.dp)) {
                BLLoadFailure("無法載入訂單", "請再試一次", onRetry = if (canRetry) ({ retryCount++ }) else null)
            }
        }
        val retry = screen.string(R.string.common_action_button_retry)

        // When
        screen.click(retry)
        screen.onMain { canRetry = false }

        // Then
        assertEquals(1, retryCount)
        screen.waitUntilGone(retry)
        assertTrue(screen.isShown("無法載入訂單"))
    }

    /** 驗證內容上方的警告出現時會朗讀，字級兩倍時重試按鈕仍看得到而且可以點 */
    @Test
    fun strip_字級兩倍的警告_朗讀訊息而且可以重試() {
        // Given
        val screen = component.show(fontScale = 2f) {
            BLStatusStrip(
                BLStatusStripKind.WARNING,
                "匯率更新失敗，顯示的是上次的內容",
                onRetry = { retryCount++ },
            )
        }

        // When
        screen.click(screen.string(R.string.common_action_button_retry))

        // Then
        assertEquals(1, retryCount)
        val message = composeRule.onNodeWithText("匯率更新失敗，顯示的是上次的內容").fetchSemanticsNode()
        assertTrue(SemanticsProperties.LiveRegion in message.config)
    }
}
