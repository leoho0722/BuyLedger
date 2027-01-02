package com.leoho.buyledger.ui.designsystem

import androidx.compose.material3.Text
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.test.assertIsDisplayed
import androidx.compose.ui.test.assertIsNotEnabled
import androidx.compose.ui.test.click
import androidx.compose.ui.test.hasContentDescription
import androidx.compose.ui.test.hasText
import androidx.compose.ui.test.isDisplayed
import androidx.compose.ui.test.isRoot
import androidx.compose.ui.test.junit4.v2.createEmptyComposeRule
import androidx.compose.ui.test.onLast
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.performTouchInput
import com.leoho.buyledger.testing.ScreenDriver
import com.leoho.buyledger.ui.overlay.LocalPresentationTracker
import com.leoho.buyledger.ui.overlay.PresentationTracker
import org.junit.Rule
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertTrue

/** 測試 sheet 的關閉要求、擋住收起與關閉動畫 */
class BLSheetTest {

    /** 讀取畫面內容的規則 */
    @get:Rule(order = 0)
    val composeRule = createEmptyComposeRule()

    /** 顯示 sheet 的畫面 */
    @get:Rule(order = 1)
    val component = ComponentRule(composeRule)

    /** 記錄 sheet 是否正在顯示 */
    private val tracker = PresentationTracker()

    /** sheet 的內容；不顯示時為 `null` */
    private var item by mutableStateOf<String?>("編輯名稱")

    /** 是否擋住收起 */
    private var isDismissBlocked by mutableStateOf(false)

    /** 收到要求時是否真的關閉 */
    private var closesOnRequest by mutableStateOf(true)

    /** 儲存中不能操作標題列 */
    private var isSaving by mutableStateOf(false)

    /** 使用者要求關閉的次數 */
    private var requestCount by mutableIntStateOf(0)

    /** 使用者送出的內容 */
    private val submissions = mutableListOf<String>()

    /** 驗證下滑、點外側、返回鍵與關閉按鈕都回報一次關閉的要求，呼叫端關閉後 sheet 消失 */
    @Test
    fun dismiss_下滑點外側返回與關閉按鈕_各回報一次而且關閉() {
        // Given
        val screen = showSheet()
        val dismissals = listOf<() -> Unit>(
            { screen.swipeDownSheet() },
            { tapOutsideSheet() },
            { screen.goBack() },
            { screen.clickDescription(CLOSE_LABEL) },
        )

        dismissals.forEachIndexed { index, dismiss ->
            screen.onMain { item = "編輯名稱" }
            screen.waitForText(BODY)

            // When
            dismiss()

            // Then
            screen.waitUntilGone(BODY)
            assertEquals(index + 1, requestCount)
        }
    }

    /** 驗證擋住收起時，下滑與點外側都不做事也不回報，返回鍵與關閉按鈕各回報一次，sheet 留在原位 */
    @Test
    fun dismiss_擋住收起_只有返回鍵與關閉按鈕回報而且留在原位() {
        // Given
        isDismissBlocked = true
        closesOnRequest = false
        val screen = showSheet()
        screen.waitForText(BODY)
        composeRule.waitForIdle()
        val originalBounds = screen.bounds(BODY)

        // When
        screen.swipeDownSheet()
        tapOutsideSheet()
        val countAfterGestures = requestCount
        screen.goBack()
        screen.waitUntil { requestCount > countAfterGestures }
        screen.clickDescription(CLOSE_LABEL)
        composeRule.waitForIdle()

        // Then
        assertEquals(0, countAfterGestures)
        assertEquals(2, requestCount)
        assertEquals(originalBounds, screen.bounds(BODY))
    }

    /** 驗證沒有擋住收起而呼叫端也沒有關閉時，sheet 重新出現 */
    @Test
    fun dismiss_收起後呼叫端沒有關閉_重新顯示() {
        // Given
        closesOnRequest = false
        val screen = showSheet()
        screen.waitForText(BODY)

        // When
        screen.swipeDownSheet()

        // Then
        screen.waitUntil { requestCount == 1 }
        composeRule.waitUntil(TIMEOUT_MILLIS) { composeRule.onNodeWithText(BODY).isDisplayed() }
        assertEquals("編輯名稱", item)
    }

    /** 驗證呼叫端關閉後，以最後的內容播完動畫才移除，這段期間仍登記為顯示中 */
    @Test
    fun close_內容變成空的_播完動畫才移除() {
        // Given
        val screen = showSheet()
        screen.waitForText(BODY)
        composeRule.waitForIdle()
        assertTrue(screen.onMain { tracker.isPresenting })

        // When
        composeRule.mainClock.autoAdvance = false
        screen.onMain { item = null }
        repeat(3) { composeRule.mainClock.advanceTimeByFrame() }
        val isShownWhileClosing = screen.isShown("編輯名稱") && screen.isShown(BODY)
        val isPresentingWhileClosing = screen.onMain { tracker.isPresenting }
        composeRule.mainClock.autoAdvance = true

        // Then
        screen.waitUntilGone(BODY)
        assertTrue(isShownWhileClosing)
        assertTrue(isPresentingWhileClosing)
        assertFalse(screen.onMain { tracker.isPresenting })
        assertEquals(0, requestCount)
    }

    /** 驗證右邊的動作收到目前的內容，儲存中關閉與動作都不能點 */
    @Test
    fun header_儲存前後_動作可以點而且儲存中停用() {
        // Given
        val screen = showSheet()
        screen.waitForText(BODY)

        // When
        screen.click(CONFIRM_LABEL)
        screen.onMain { isSaving = true }

        // Then
        assertEquals(listOf("編輯名稱"), submissions)
        composeRule.onNode(hasContentDescription(CLOSE_LABEL)).assertIsNotEnabled()
        composeRule.onNode(hasText(CONFIRM_LABEL)).assertIsNotEnabled()
    }

    /** 驗證系統字級兩倍時標題移到按鈕下方，標題與動作都看得到 */
    @Test
    fun header_字級兩倍_標題在按鈕下方() {
        // Given
        val screen = showSheet()

        // When
        screen.setFontScale(2f)
        screen.waitForText(BODY)

        // Then
        composeRule.onNodeWithText("編輯名稱").assertIsDisplayed()
        composeRule.onNodeWithText(CONFIRM_LABEL).assertIsDisplayed()
        assertTrue(screen.bounds("編輯名稱").top >= screen.bounds(CONFIRM_LABEL).bottom)
    }

    /** 點 sheet 上方變暗的範圍；sheet 的視窗佔滿整個畫面 */
    private fun tapOutsideSheet() {
        composeRule.onAllNodes(isRoot()).onLast().performTouchInput { click(Offset(centerX, height * SCRIM_RATIO)) }
        composeRule.waitForIdle()
    }

    /**
     * 顯示 sheet，內容與行為由各個狀態決定
     *
     * @return 操作畫面的物件
     */
    private fun showSheet(): ScreenDriver = component.show {
        CompositionLocalProvider(LocalPresentationTracker provides tracker) {
            BLSheet(
                item = item,
                title = { it },
                closeLabel = CLOSE_LABEL,
                onDismissRequest = {
                    requestCount++
                    if (closesOnRequest) item = null
                },
                isDismissBlocked = isDismissBlocked,
                isCloseEnabled = !isSaving,
                confirm = { BLSheetAction(CONFIRM_LABEL, isEnabled = !isSaving) { submissions += it } },
            ) { Text(BODY) }
        }
    }

    /** 測試共用的內容 */
    private companion object {

        /** 關閉按鈕朗讀的名稱 */
        const val CLOSE_LABEL = "取消"

        /** 右邊的動作 */
        const val CONFIRM_LABEL = "儲存"

        /** sheet 裡的內容 */
        const val BODY = "可以編輯的內容"

        /** 變暗的範圍裡的一點，離視窗上緣的距離佔高度的比例 */
        const val SCRIM_RATIO = 0.2f

        /** 等待重新顯示的上限 */
        const val TIMEOUT_MILLIS = 10_000L
    }
}
