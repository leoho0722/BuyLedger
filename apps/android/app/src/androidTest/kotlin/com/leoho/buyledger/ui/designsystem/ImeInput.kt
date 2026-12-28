package com.leoho.buyledger.ui.designsystem

import android.view.inputmethod.InputConnection
import androidx.compose.ui.test.junit4.ComposeTestRule
import com.leoho.buyledger.testing.ScreenDriver
import kotlin.test.assertEquals

/**
 * 以輸入法使用的介面逐步輸入，每一步都確認呼叫端與畫面的文字相同
 *
 * 不經過螢幕鍵盤，所以真正的注音輸入法仍要另外操作一次
 *
 * @property composeRule 讀取畫面內容的規則
 * @property screen 欄位已經取得焦點的畫面
 * @property connection 和欄位溝通的介面；整個測試使用同一個，重新取得會中斷組字
 * @property label 正在輸入的欄位
 * @property currentText 讀取呼叫端持有的文字
 */
internal class ImeInput(
    private val composeRule: ComposeTestRule,
    private val screen: ScreenDriver,
    private val connection: InputConnection,
    private val label: String,
    private val currentText: () -> String,
) {

    init {
        // 欄位剛取得焦點時會略過以舊的內容回報的游標
        composeRule.waitForIdle()
    }

    /** 游標前面的文字 */
    val textBeforeCursor: String
        get() = screen.onMain { connection.getTextBeforeCursor(MAX_LENGTH, 0) }.toString()

    /**
     * 執行一步輸入，等畫面更新後比較文字
     *
     * @param expected 這一步之後的完整文字
     * @param step 輸入法的操作
     */
    fun enter(expected: String, step: InputConnection.() -> Unit) {
        screen.onMain { connection.step() }
        composeRule.waitForIdle()
        assertEquals(expected, currentText(), "呼叫端的文字")
        assertEquals(expected, screen.fieldText(label), "畫面的文字")
    }

    /** 讀取的範圍 */
    private companion object {

        /** 比測試的文字都長 */
        const val MAX_LENGTH = 100
    }
}
