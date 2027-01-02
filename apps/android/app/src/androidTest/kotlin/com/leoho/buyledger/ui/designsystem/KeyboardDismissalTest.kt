package com.leoho.buyledger.ui.designsystem

import android.accessibilityservice.AccessibilityServiceInfo
import android.app.UiAutomation
import android.content.ClipData
import android.content.ClipboardManager
import android.graphics.Rect
import android.os.Build
import android.os.SystemClock
import android.view.InputDevice
import android.view.MotionEvent
import android.view.accessibility.AccessibilityNodeInfo
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.saveable.rememberSaveableStateHolder
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.semantics.SemanticsProperties
import androidx.compose.ui.test.SemanticsNodeInteraction
import androidx.compose.ui.test.hasContentDescription
import androidx.compose.ui.test.hasSetTextAction
import androidx.compose.ui.test.isDisplayed
import androidx.compose.ui.test.junit4.v2.createEmptyComposeRule
import androidx.compose.ui.test.longClick
import androidx.compose.ui.test.onNodeWithTag
import androidx.compose.ui.test.performTouchInput
import androidx.compose.ui.test.swipeUp
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.test.platform.app.InstrumentationRegistry
import com.leoho.buyledger.testing.ScreenDriver
import io.github.leoho0722.leokit.components.LKButton
import org.junit.Assume.assumeTrue
import org.junit.Rule
import kotlin.test.AfterTest
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertNotNull
import kotlin.test.assertTrue

/** 測試捲動或離開畫面時收起鍵盤，而操作其他元件與系統文字選單時不收起 */
class KeyboardDismissalTest {

    /** 讀取畫面內容的規則 */
    @get:Rule(order = 0)
    val composeRule = createEmptyComposeRule()

    /** 顯示表單的畫面 */
    @get:Rule(order = 1)
    val component = ComponentRule(composeRule)

    /** 客戶名稱 */
    private var name by mutableStateOf("林書宇")

    /** 收款金額 */
    private var amount by mutableStateOf("2500")

    /** 在表單最下面的金額 */
    private var lastAmount by mutableStateOf("0")

    /** 備註，比多行欄位的高度長 */
    private var notes by mutableStateOf(List(12) { "第 ${it + 1} 行" }.joinToString("\n"))

    /** 備註的欄位 */
    private val notesField: SemanticsNodeInteraction
        get() = composeRule.onNode(hasSetTextAction() and hasContentDescription(NOTES_LABEL))

    /** 使用者按下按鈕的次數 */
    private var clickCount = 0

    /** 讀取其他視窗與點擊系統的畫面 */
    private val uiAutomation: UiAutomation = InstrumentationRegistry.getInstrumentation().uiAutomation

    /** 開始之前 [uiAutomation] 的設定；沒有改過時為 `null` */
    private var originalServiceFlags: Int? = null

    /** 還原 [uiAutomation] 的設定 */
    @AfterTest
    fun restoreServiceFlags() {
        val flags = originalServiceFlags ?: return
        uiAutomation.serviceInfo = uiAutomation.serviceInfo.also { it.flags = flags }
    }

    // spectra-scenario: text-input-ergonomics / Scrolling dismisses the keyboard
    // spectra-scenario: keyboard-dismissal-paths / Scrollable screen dismisses on scroll
    /** 驗證文字與數字欄位都在捲動內容時清除焦點並收起鍵盤，輸入的值保留 */
    @Test
    fun scroll_輸入中捲動內容_收起鍵盤並保留輸入() {
        // Given
        val screen = showForm()

        listOf(NAME_LABEL to "小姐", AMOUNT_LABEL to "1000").forEach { (label, text) ->
            screen.type(label, text)
            assertTrue(screen.isFocused(label), label)

            // When
            composeRule.onNodeWithTag(FORM_TAG).performTouchInput { swipeUp() }

            // Then
            assertFalse(screen.isFocused(label), label)
            screen.waitUntil { !screen.isKeyboardShown() }
        }
        assertEquals("林書宇小姐", name)
        assertEquals("1000", amount)
    }

    /** 驗證很短地滑一下，手指放開之後內容才捲動時，仍然收起鍵盤 */
    @Test
    fun flick_放開之後內容才捲動_收起鍵盤() {
        // Given
        val screen = showForm()
        screen.type(NAME_LABEL, "小姐")
        screen.waitForKeyboard(NAME_LABEL)

        // When
        flickForm(screen)
        composeRule.waitForIdle()

        // Then
        val scrollRange = composeRule
            .onNodeWithTag(FORM_TAG)
            .fetchSemanticsNode()
            .config[SemanticsProperties.VerticalScrollAxisRange]
        assertTrue(scrollRange.value() > 0f, "內容沒有捲動")
        assertFalse(screen.isFocused(NAME_LABEL))
        screen.waitUntil { !screen.isKeyboardShown() }
    }

    /** 驗證欄位在看不到的地方時，自動捲動到看得到之後仍可以繼續輸入 */
    @Test
    fun type_欄位在畫面外_捲動後保留焦點() {
        // Given
        val screen = showForm()

        // When
        screen.type(LAST_LABEL, "12")

        // Then
        val lastField = composeRule.onNode(hasSetTextAction() and hasContentDescription(LAST_LABEL))
        // 鍵盤升起時畫面還會再捲動
        composeRule.waitUntil("欄位沒有捲動到看得到的地方", SCROLL_TIMEOUT_MILLIS) { lastField.isDisplayed() }
        composeRule.waitForIdle()
        assertTrue(screen.isFocused(LAST_LABEL), "自動捲動後失去焦點")
        assertEquals("12", lastAmount)
    }

    // spectra-scenario: keyboard-dismissal-paths / Interactive controls are unaffected
    /** 驗證輸入中點選按鈕時執行按鈕的動作，欄位的焦點不變 */
    @Test
    fun click_輸入中點選按鈕_保留焦點() {
        // Given
        val screen = showForm()
        screen.type(NAME_LABEL, "小姐")

        // When
        screen.click(BUTTON_LABEL)

        // Then
        assertEquals(1, clickCount)
        assertTrue(screen.isFocused(NAME_LABEL))
    }

    /** 驗證在多行欄位內捲動文字時焦點與鍵盤不變；文字捲到底之後繼續拖曳，外層的內容捲動時才收起鍵盤 */
    @Test
    fun scroll_多行欄位捲動自己的文字_外層捲動時才收起鍵盤() {
        // Given
        val screen = showNotesForm()
        screen.type(NOTES_LABEL, "，放在管理室")
        composeRule.waitForIdle()
        val originalTop = readNotesTop()
        val wasKeyboardShown = screen.isKeyboardShown()

        // When
        dragNotes(60.dp)
        dragNotes((-30).dp)
        val isFocusedAfterTextScroll = screen.isFocused(NOTES_LABEL)
        val topAfterTextScroll = readNotesTop()
        val isKeyboardShownAfterTextScroll = screen.isKeyboardShown()
        dragNotes((-200).dp)

        // Then
        assertTrue(isFocusedAfterTextScroll, "捲動欄位的文字後失去焦點")
        // 模擬器可能沒有顯示螢幕鍵盤
        if (wasKeyboardShown) assertTrue(isKeyboardShownAfterTextScroll, "捲動欄位的文字後收起鍵盤")
        assertEquals(originalTop, topAfterTextScroll, "捲動欄位的文字時外層跟著捲動")
        assertTrue(readNotesTop() < originalTop, "文字捲到底之後外層沒有捲動")
        assertFalse(screen.isFocused(NOTES_LABEL))
        screen.waitUntil { !screen.isKeyboardShown() }
    }

    // spectra-scenario: keyboard-dismissal-paths / Focus does not persist across presentations
    /** 驗證輸入中關閉畫面再開啟，文字與數字欄位都沒有焦點，鍵盤不自己出現 */
    @Test
    fun reopen_輸入中關閉再開啟_不恢復焦點與鍵盤() {
        // Given
        var isPresented by mutableStateOf(true)
        val screen = component.show {
            // 和畫面堆疊一樣保存離開的畫面的狀態
            val savedScreens = rememberSaveableStateHolder()
            if (isPresented) savedScreens.SaveableStateProvider(FORM_TAG) { FormScreen() }
        }

        listOf(NAME_LABEL to "小姐", AMOUNT_LABEL to "1000").forEach { (label, text) ->
            screen.type(label, text)
            assertTrue(screen.isFocused(label), label)

            // When
            screen.onMain { isPresented = false }
            // 鍵盤還沒升起時下一行會立刻通過，所以先等畫面移除
            composeRule.waitForIdle()
            screen.waitUntil { !screen.isKeyboardShown() }
            screen.onMain { isPresented = true }
            composeRule.waitForIdle()

            // Then
            assertFalse(screen.isFocused(label), label)
            assertFalse(screen.isKeyboardShown(), label)
        }
    }

    // spectra-scenario: keyboard-dismissal-paths / System text menu does not dismiss the keyboard
    /** 驗證長按欄位開啟系統的文字選單並點貼上，文字貼上而且焦點與鍵盤不變 */
    @Test
    fun paste_點系統文字選單的貼上_貼上文字而且保留焦點與鍵盤() {
        // Given
        assumeTrue(
            "37 以上的文字選單由系統另外繪製，不在讀得到的視窗裡，要手動確認",
            Build.VERSION.SDK_INT < Build.VERSION_CODES.CINNAMON_BUN,
        )
        name = ORIGINAL_NAME
        val screen = showForm()
        val activity = screen.activity
        activity
            .getSystemService(ClipboardManager::class.java)
            .setPrimaryClip(ClipData.newPlainText(NAME_LABEL, PASTED_TEXT))
        allowReadingOtherWindows()
        screen.type(NAME_LABEL, "")
        composeRule.waitForIdle()
        // 長按文字會選取整個單字並開啟選單
        composeRule
            .onNode(hasSetTextAction() and hasContentDescription(NAME_LABEL))
            .performTouchInput { longClick(Offset(width * TEXT_POSITION_RATIO, centerY)) }
        val pasteLabel = activity.getString(android.R.string.paste)
        composeRule.waitUntil("系統的文字選單有「$pasteLabel」", MENU_TIMEOUT_MILLIS) {
            findMenuItem(pasteLabel) != null
        }
        val wasKeyboardShown = screen.isKeyboardShown()

        // When
        tap(assertNotNull(findMenuItem(pasteLabel)))
        screen.waitUntil { name != ORIGINAL_NAME }

        // Then
        assertEquals(PASTED_TEXT, name)
        assertTrue(screen.isFocused(NAME_LABEL), "點選單之後失去焦點")
        // 模擬器可能沒有顯示螢幕鍵盤
        if (wasKeyboardShown) assertTrue(screen.isKeyboardShown(), "點選單之後收起鍵盤")
    }

    /**
     * 顯示比畫面長的表單
     *
     * @return 操作畫面的物件
     */
    private fun showForm(): ScreenDriver = component.show { FormScreen() }

    /** 比畫面長的表單 */
    @Composable
    private fun FormScreen() {
        BLScreen(title = "編輯訂單") { padding ->
            Column(Modifier.padding(padding).testTag(FORM_TAG).verticalScroll(rememberScrollState())) {
                LKButton(BUTTON_LABEL, onClick = { clickCount++ })
                BLTextField(name, onValueChange = { name = it }, label = NAME_LABEL)
                BLNumberField(amount, onValueChange = { amount = it }, label = AMOUNT_LABEL, Modifier.fillMaxWidth())
                Box(Modifier.height(2_000.dp))
                BLNumberField(lastAmount, { lastAmount = it }, label = LAST_LABEL, Modifier.fillMaxWidth())
            }
        }
    }

    /** 讓 [uiAutomation] 讀得到系統的文字選單這類另外開啟的視窗 */
    private fun allowReadingOtherWindows() {
        val info = uiAutomation.serviceInfo
        originalServiceFlags = info.flags
        info.flags = info.flags or AccessibilityServiceInfo.FLAG_RETRIEVE_INTERACTIVE_WINDOWS
        uiAutomation.serviceInfo = info
    }

    /**
     * 找出系統文字選單裡的一個項目；選單在另一個視窗，不在 Compose 的樹裡
     *
     * @param label 項目的文字
     * @return 看得到的項目；沒有時為 `null`
     */
    private fun findMenuItem(label: String): AccessibilityNodeInfo? = uiAutomation.windows
        .mapNotNull { it.root }
        .flatMap { it.findAccessibilityNodeInfosByText(label) }
        .firstOrNull { it.isVisibleToUser && it.text?.toString().equals(label, ignoreCase = true) }

    /**
     * 像使用者一樣點一下畫面上的一個項目
     *
     * @param node 要點的項目
     */
    private fun tap(node: AccessibilityNodeInfo) {
        val bounds = Rect().also { node.getBoundsInScreen(it) }
        val downTime = SystemClock.uptimeMillis()
        listOf(MotionEvent.ACTION_DOWN, MotionEvent.ACTION_UP).forEach { action ->
            val event = MotionEvent.obtain(
                downTime,
                SystemClock.uptimeMillis(),
                action,
                bounds.exactCenterX(),
                bounds.exactCenterY(),
                0,
            )
            event.source = InputDevice.SOURCE_TOUCHSCREEN
            uiAutomation.injectInputEvent(event, true)
            event.recycle()
        }
        composeRule.waitForIdle()
    }

    /**
     * 在表單上往上滑，按下、移動與放開在同一次處理裡送出，內容來不及在放開之前捲動
     *
     * @param screen 顯示著表單的畫面
     */
    private fun flickForm(screen: ScreenDriver) {
        val bounds = composeRule.onNodeWithTag(FORM_TAG).fetchSemanticsNode().boundsInWindow
        val endY = bounds.center.y
        screen.onMain {
            val downTime = SystemClock.uptimeMillis()
            listOf(
                MotionEvent.ACTION_DOWN to bounds.bottom - 1f,
                MotionEvent.ACTION_MOVE to endY,
                MotionEvent.ACTION_UP to endY,
            ).forEachIndexed { index, (action, y) ->
                val eventTime = downTime + index * EVENT_INTERVAL_MILLIS
                val event = MotionEvent.obtain(downTime, eventTime, action, bounds.center.x, y, 0)
                event.source = InputDevice.SOURCE_TOUCHSCREEN
                screen.activity.window.decorView
                    .dispatchTouchEvent(event)
                event.recycle()
            }
        }
    }

    /**
     * 顯示有多行備註的表單，備註比欄位的高度長，表單比畫面長
     *
     * @return 操作畫面的物件
     */
    private fun showNotesForm(): ScreenDriver = component.show {
        BLScreen(title = "編輯訂單") { padding ->
            Column(Modifier.padding(padding).verticalScroll(rememberScrollState())) {
                Box(Modifier.height(200.dp))
                BLTextField(notes, onValueChange = { notes = it }, label = NOTES_LABEL, maxLines = 4)
                Box(Modifier.height(2_000.dp))
            }
        }
    }

    /**
     * 從備註欄位的中間上下拖曳
     *
     * @param distance 拖曳的距離，正值往下
     */
    private fun dragNotes(distance: Dp) {
        notesField.performTouchInput {
            down(center)
            repeat(DRAG_STEP_COUNT) { moveBy(Offset(0f, distance.toPx() / DRAG_STEP_COUNT)) }
            // 停住再放開，放開之後不會繼續捲動
            advanceEventTime(HOLD_MILLIS)
            up()
        }
        composeRule.waitForIdle()
    }

    /**
     * 備註欄位離畫面上緣的距離，外層捲動時才會改變
     *
     * @return 像素
     */
    private fun readNotesTop(): Float = notesField.fetchSemanticsNode().positionInRoot.y

    /** 測試共用的名稱 */
    private companion object {

        /** 可以捲動的表單 */
        const val FORM_TAG = "form"

        /** 文字欄位的名稱 */
        const val NAME_LABEL = "客戶名稱"

        /** 數字欄位的名稱 */
        const val AMOUNT_LABEL = "收款金額"

        /** 最下面的數字欄位的名稱 */
        const val LAST_LABEL = "其他費用"

        /** 多行欄位的名稱 */
        const val NOTES_LABEL = "備註"

        /** 按鈕的文字 */
        const val BUTTON_LABEL = "取用資料"

        /** 很短地滑一下時，兩個觸控事件之間的時間 */
        const val EVENT_INTERVAL_MILLIS = 8L

        /** 拖曳分成幾次移動 */
        const val DRAG_STEP_COUNT = 10

        /** 放開之前停住的時間 */
        const val HOLD_MILLIS = 200L

        /** 長按選取之前的客戶名稱，整段是一個單字 */
        const val ORIGINAL_NAME = "ABCDEF"

        /** 放進剪貼簿的文字 */
        const val PASTED_TEXT = "小姐"

        /** 長按的位置離欄位左緣的距離佔寬度的比例，落在文字上 */
        const val TEXT_POSITION_RATIO = 0.1f

        /** 等系統文字選單出現的上限 */
        const val MENU_TIMEOUT_MILLIS = 10_000L

        /** 等欄位捲動到看得到的地方的上限 */
        const val SCROLL_TIMEOUT_MILLIS = 5_000L
    }
}
