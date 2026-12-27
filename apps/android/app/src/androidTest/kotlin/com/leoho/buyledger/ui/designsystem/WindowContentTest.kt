package com.leoho.buyledger.ui.designsystem

import androidx.compose.material3.Text
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.saveable.rememberSaveableStateHolder
import androidx.compose.runtime.setValue
import androidx.compose.ui.semantics.SemanticsProperties
import androidx.compose.ui.test.SemanticsMatcher
import androidx.compose.ui.test.SemanticsNodeInteraction
import androidx.compose.ui.test.hasAnyAncestor
import androidx.compose.ui.test.isDialog
import androidx.compose.ui.test.junit4.v2.createEmptyComposeRule
import androidx.compose.ui.test.performTouchInput
import androidx.compose.ui.test.swipeUp
import com.leoho.buyledger.testing.ScreenDriver
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertTrue
import org.junit.Rule

/** 測試視窗裡的捲動位置跟著開啟它的畫面保存；照片檢視由訂單的流程測試驗證 */
class WindowContentTest {

    /** 讀取畫面內容的規則 */
    @get:Rule(order = 0)
    val composeRule = createEmptyComposeRule()

    /** 顯示對話框或 sheet 的畫面 */
    @get:Rule(order = 1)
    val component = ComponentRule(composeRule)

    /** 是否顯示開啟視窗的畫面，鎖定 App 時不顯示 */
    private var isScreenVisible by mutableStateOf(true)

    /** 對話框是否開啟 */
    private var isDialogOpen by mutableStateOf(true)

    /** sheet 的標題；不顯示時為 `null` */
    private var sheetTitle by mutableStateOf<String?>(TITLE)

    /** 視窗裡可以捲動的說明 */
    private val message: SemanticsNodeInteraction
        get() = composeRule.onNode(
            SemanticsMatcher.keyIsDefined(SemanticsProperties.VerticalScrollAxisRange) and hasAnyAncestor(isDialog()),
        )

    /** 驗證捲動說明之後畫面暫時不顯示，回來時停在同一個位置；關閉再開啟則從頭開始 */
    @Test
    fun dialog_捲動之後畫面暫時不顯示_位置不變而再次開啟時從頭開始() {
        // Given
        val screen = component.show {
            val savedScreen = rememberSaveableStateHolder()
            if (isScreenVisible) {
                savedScreen.SaveableStateProvider("screen") {
                    if (isDialogOpen) BLNoticeDialog(TITLE, message = LONG_MESSAGE, onDismiss = {})
                }
            }
        }
        screen.waitForText(TITLE)
        message.performTouchInput { swipeUp() }
        val originalOffset = readOffset()

        // When
        hideScreen(screen)
        showScreen(screen)
        screen.waitForText(TITLE)
        val restoredOffset = readOffset()
        screen.onMain { isDialogOpen = false }
        screen.waitUntilGone(TITLE)
        screen.onMain { isDialogOpen = true }
        screen.waitForText(TITLE)

        // Then
        assertTrue(originalOffset > 0f, "說明沒有捲動")
        assertEquals(originalOffset, restoredOffset)
        assertEquals(0f, readOffset())
    }

    /** 驗證 sheet 捲動之後畫面暫時不顯示時位置不變；在那段期間關閉時，之後再開啟則從頭開始 */
    @Test
    fun sheet_畫面不顯示的期間關閉_再次開啟時從頭開始() {
        // Given
        val screen = component.show {
            val savedScreen = rememberSaveableStateHolder()
            if (isScreenVisible) {
                savedScreen.SaveableStateProvider("screen") {
                    BLSheet(
                        item = sheetTitle,
                        title = { it },
                        closeLabel = "關閉",
                        onDismissRequest = {},
                    ) { Text(LONG_MESSAGE) }
                }
            }
        }
        screen.waitForText(TITLE)
        message.performTouchInput { swipeUp() }
        val originalOffset = readOffset()
        hideScreen(screen)
        showScreen(screen)
        screen.waitForText(TITLE)
        val restoredOffset = readOffset()

        // When
        hideScreen(screen)
        screen.onMain { sheetTitle = null }
        showScreen(screen)
        val isShownWhileClosed = screen.isShown(TITLE)
        screen.onMain { sheetTitle = TITLE }
        screen.waitForText(TITLE)

        // Then
        assertTrue(originalOffset > 0f, "說明沒有捲動")
        assertEquals(originalOffset, restoredOffset)
        assertFalse(isShownWhileClosed)
        assertEquals(0f, readOffset())
    }

    /**
     * 不顯示開啟視窗的畫面，等到視窗跟著消失
     *
     * @param screen 顯示著視窗的畫面
     */
    private fun hideScreen(screen: ScreenDriver) {
        screen.onMain { isScreenVisible = false }
        screen.waitUntilGone(TITLE)
    }

    /**
     * 再次顯示開啟視窗的畫面
     *
     * @param screen [hideScreen] 之後的畫面
     */
    private fun showScreen(screen: ScreenDriver) {
        screen.onMain { isScreenVisible = true }
        composeRule.waitForIdle()
    }

    /**
     * 等捲動停止，再讀取說明捲動的距離
     *
     * @return 像素
     */
    private fun readOffset(): Float {
        composeRule.waitForIdle()
        return message.fetchSemanticsNode().config[SemanticsProperties.VerticalScrollAxisRange].value()
    }

    /** 測試共用的內容 */
    private companion object {

        /** 視窗的標題 */
        const val TITLE = "無法傳送提醒"

        /** 放不下、要捲動才看得完的說明 */
        val LONG_MESSAGE = "很長的說明\n".repeat(200)
    }
}
