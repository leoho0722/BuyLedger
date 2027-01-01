package com.leoho.buyledger.testing

import android.accessibilityservice.AccessibilityService
import android.accessibilityservice.AccessibilityServiceInfo
import android.app.UiAutomation
import android.graphics.Insets
import android.os.SystemClock
import android.view.WindowInsets
import android.view.accessibility.AccessibilityWindowInfo
import android.view.inputmethod.EditorInfo
import android.view.inputmethod.InputConnection
import android.view.inspector.WindowInspector
import androidx.activity.ComponentActivity
import androidx.annotation.StringRes
import androidx.appcompat.app.AppCompatDelegate
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Rect
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.toPixelMap
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.SemanticsActions
import androidx.compose.ui.semantics.SemanticsNode
import androidx.compose.ui.semantics.SemanticsProperties
import androidx.compose.ui.semantics.getOrNull
import androidx.compose.ui.test.SemanticsMatcher
import androidx.compose.ui.test.SemanticsNodeInteraction
import androidx.compose.ui.test.assertIsDisplayed
import androidx.compose.ui.test.captureToImage
import androidx.compose.ui.test.click
import androidx.compose.ui.test.filterToOne
import androidx.compose.ui.test.hasAnyAncestor
import androidx.compose.ui.test.hasClickAction
import androidx.compose.ui.test.hasContentDescription
import androidx.compose.ui.test.hasScrollToNodeAction
import androidx.compose.ui.test.hasSetTextAction
import androidx.compose.ui.test.hasTestTag
import androidx.compose.ui.test.hasText
import androidx.compose.ui.test.junit4.ComposeTestRule
import androidx.compose.ui.test.longClick
import androidx.compose.ui.test.onAllNodesWithText
import androidx.compose.ui.test.onAncestors
import androidx.compose.ui.test.onFirst
import androidx.compose.ui.test.onLast
import androidx.compose.ui.test.onNodeWithTag
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.onRoot
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performImeAction
import androidx.compose.ui.test.performScrollTo
import androidx.compose.ui.test.performScrollToNode
import androidx.compose.ui.test.performSemanticsAction
import androidx.compose.ui.test.performTextInput
import androidx.compose.ui.test.performTextReplacement
import androidx.compose.ui.test.performTouchInput
import androidx.compose.ui.test.swipeDown
import androidx.compose.ui.test.swipeLeft
import androidx.compose.ui.text.TextLayoutResult
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.toSize
import androidx.core.os.LocaleListCompat
import androidx.lifecycle.Lifecycle
import androidx.lifecycle.ProcessLifecycleOwner
import androidx.test.core.app.ActivityScenario
import androidx.test.platform.app.InstrumentationRegistry
import com.leoho.buyledger.R
import java.util.Locale
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertNotNull
import kotlin.test.assertTrue

/** 在有面板名稱的範圍裡，例如 sheet 的內容；sheet 也是對話框，和全螢幕的對話框以此分辨 */
internal val hasPaneAncestor = hasAnyAncestor(SemanticsMatcher.keyIsDefined(SemanticsProperties.PaneTitle))

/** 觸控目標每一邊的最小尺寸 */
private val minimumTouchSize = 48.dp

/** 相鄰的觸控範圍可以重疊的寬度，分段按鈕共用一條邊框 */
private val touchOverlapTolerance = 1.5.dp

/** 版面換算成像素時的誤差 */
private const val ROUNDING_PIXELS = 1f

/**
 * 操作與觀察一個畫面；等待條件成立時最多等 10 秒
 *
 * @property composeRule 讀取畫面內容的規則
 * @property scenario 受測的 Activity
 */
class ScreenDriver(
    private val composeRule: ComposeTestRule,
    private val scenario: ActivityScenario<out ComponentActivity>,
) : AutoCloseable {

    /** 對系統做旋轉與返回等操作 */
    private val uiAutomation: UiAutomation = InstrumentationRegistry.getInstrumentation().uiAutomation

    /** 開始之前的深色模式；沒有改過時為 `null` */
    private var originalNightMode: String? = null

    /** 是否旋轉過 */
    private var isRotated = false

    /** 開始之前的 App 語言；沒有改過時為 `null` */
    private var originalAppLocales: LocaleListCompat? = null

    /** 開始之前的系統字級，系統沒有設定時是 [NO_SETTING]；沒有改過時為 `null` */
    private var originalFontScale: String? = null

    /** [openInputConnection] 停用的輸入法 */
    private val inputMethods = DeviceInputMethods()

    /** 目前的 Activity，重建之後是另一個物件 */
    val activity: ComponentActivity
        get() {
            lateinit var current: ComponentActivity
            scenario.onActivity { current = it }
            return current
        }

    /** 畫面上目前的每一段文字，由上而下 */
    val texts: List<String>
        get() = composeRule
            .onAllNodes(SemanticsMatcher.keyIsDefined(SemanticsProperties.Text), useUnmergedTree = true)
            .fetchSemanticsNodes()
            .sortedBy { it.positionInRoot.y }
            .flatMap { node -> node.config[SemanticsProperties.Text].map { it.text } }

    /** 畫面使用的語言，和 App 一樣由字串資源決定 */
    val locale: Locale
        get() = Locale.forLanguageTag(string(R.string.app_language_tag))

    /**
     * 讀取字串資源，語言和畫面相同
     *
     * @param id 字串資源
     * @param arguments 填入字串的內容
     * @return 畫面會顯示的文字
     */
    fun string(@StringRes id: Int, vararg arguments: Any): String = activity.getString(id, *arguments)

    /**
     * 等到畫面出現一段文字
     *
     * @param text 完整的文字
     */
    fun waitForText(text: String) {
        composeRule.waitUntil(TIMEOUT_MILLIS) { isShown(text) }
    }

    /**
     * 等到畫面出現一個字串資源
     *
     * @param id 沒有參數的字串資源
     */
    fun waitForText(@StringRes id: Int) {
        waitForText(string(id))
    }

    /**
     * 等到一個條件成立
     *
     * @param condition 在主執行緒檢查的條件，不可以使用 [activity]
     */
    fun waitUntil(condition: () -> Boolean) {
        composeRule.waitUntil(TIMEOUT_MILLIS) { onMain(condition) }
    }

    /**
     * 等到一段文字消失
     *
     * @param text 完整的文字
     */
    fun waitUntilGone(text: String) {
        composeRule.waitUntil(TIMEOUT_MILLIS) { !isShown(text) }
    }

    /**
     * 等到有這個標題的 sheet 出現；標題可能和後面畫面上的文字相同，所以只看 sheet 裡面
     *
     * @param title sheet 的標題
     */
    fun waitForSheet(title: String) {
        composeRule.waitUntil(TIMEOUT_MILLIS) { exists(hasText(title) and hasPaneAncestor) }
    }

    /**
     * 等到有這個標題的 sheet 關閉
     *
     * @param title sheet 的標題
     */
    fun waitUntilSheetClosed(title: String) {
        composeRule.waitUntil(TIMEOUT_MILLIS) { !exists(hasText(title) and hasPaneAncestor) }
    }

    /**
     * 經過一段真實的時間之後，確認一段文字沒有出現
     *
     * @param text 完整的文字
     * @return 期間結束時仍沒有出現
     */
    fun staysHidden(text: String): Boolean {
        SystemClock.sleep(QUIET_MILLIS)
        composeRule.waitForIdle()
        return !isShown(text)
    }

    /**
     * 目前有沒有一段文字
     *
     * @param text 完整的文字
     * @return 任何一個視窗裡有時為 `true`
     */
    fun isShown(text: String): Boolean =
        composeRule.onAllNodesWithText(text).fetchSemanticsNodes(atLeastOneRootRequired = false).isNotEmpty()

    /**
     * 點擊有這段文字的按鈕
     *
     * @param text 按鈕的文字
     */
    fun click(text: String) {
        findButton(text).performClick()
    }

    /**
     * 捲動到按鈕再點擊
     *
     * @param text 按鈕的文字
     */
    fun scrollAndClick(text: String) {
        findButton(text).performScrollTo().performClick()
    }

    /**
     * 把畫面上唯一的直向清單捲動到一段文字；清單裡沒有時失敗
     *
     * @param text 完整的文字
     */
    fun scrollListTo(text: String) {
        composeRule.onNode(isVerticalList).performScrollToNode(hasText(text))
    }

    /**
     * 捲動到按鈕再點擊，不論它在清單或在捲動的欄裡
     *
     * @param text 按鈕的文字
     */
    fun revealAndClick(text: String) {
        if (exists(isVerticalList)) {
            // 清單只建立看得到的列，要先捲動才找得到
            scrollListTo(text)
            click(text)
        } else {
            scrollAndClick(text)
        }
    }

    /**
     * 目前有沒有一個朗讀的說明，用來找只有圖示的按鈕與圖表
     *
     * @param description 完整的說明
     * @return 任何一個視窗裡有時為 `true`
     */
    fun isDescribed(description: String): Boolean = exists(hasContentDescription(description))

    /**
     * 等到畫面出現一個朗讀的說明
     *
     * @param description 完整的說明
     */
    fun waitForDescription(description: String) {
        composeRule.waitUntil(TIMEOUT_MILLIS) { isDescribed(description) }
    }

    /**
     * 點擊以說明朗讀的按鈕，例如只有圖示的返回鍵
     *
     * @param description 按鈕的說明
     */
    fun clickDescription(description: String) {
        composeRule.onNode(hasContentDescription(description) and hasClickAction()).performClick()
    }

    /**
     * 目前有沒有一個標記；同名的列只能以標記分辨
     *
     * @param tag 元素的 `testTag`
     * @return 任何一個視窗裡有時為 `true`
     */
    fun isTagged(tag: String): Boolean = exists(hasTestTag(tag))

    /**
     * 等到畫面出現一個標記
     *
     * @param tag 元素的 `testTag`
     */
    fun waitForTag(tag: String) {
        composeRule.waitUntil(TIMEOUT_MILLIS) { isTagged(tag) }
    }

    /**
     * 等唯一的直向清單讀到有這個標記的列，再捲動到那裡；清單只建立看得到的列，所以不能先用 [waitForTag] 等
     *
     * @param tag 元素的 `testTag`
     */
    fun scrollListToTag(tag: String) {
        composeRule.waitUntil("清單裡有 $tag", TIMEOUT_MILLIS) {
            try {
                composeRule.onNode(isVerticalList).performScrollToNode(hasTestTag(tag))
                true
            } catch (_: AssertionError) {
                // 還在讀取，清單或那一列還沒出現
                false
            }
        }
    }

    /**
     * 點擊有這個標記的元素
     *
     * @param tag 元素的 `testTag`
     */
    fun clickTag(tag: String) {
        composeRule.onNodeWithTag(tag).performClick()
    }

    /**
     * 切換到一個分頁；畫面標題可能和分頁同名，所以只看分頁列
     *
     * @param title 分頁的名稱
     */
    fun selectTab(title: String) {
        composeRule.onNode(hasText(title) and isTab).performClick()
    }

    /**
     * 長按有這段文字的元素
     *
     * @param text 完整的文字
     */
    fun longClick(text: String) {
        composeRule
            .onAllNodesWithText(text)
            .filterToOne(SemanticsMatcher.keyIsDefined(SemanticsActions.OnLongClick))
            .performTouchInput { longClick() }
    }

    /** 從最上面的 sheet 的把手往下滑到底 */
    fun swipeDownSheet() {
        composeRule
            .onAllNodes(SemanticsMatcher.keyIsDefined(SemanticsProperties.PaneTitle))
            .onLast()
            .performTouchInput { swipeDown(startY = top + SHEET_HANDLE_OFFSET.toPx()) }
        composeRule.waitForIdle()
    }

    /**
     * 在一個元素上往左滑，例如看下一張照片
     *
     * @param description 元素的說明
     */
    fun swipeLeft(description: String) {
        composeRule.onNode(hasContentDescription(description)).performTouchInput { swipeLeft() }
        composeRule.waitForIdle()
    }

    /**
     * 一段文字的位置，用來確認排列與有沒有超出畫面
     *
     * @param text 完整的文字，畫面上只能有一個
     * @return 在所屬視窗裡的範圍 (像素)，被裁切的部分不計
     */
    fun bounds(text: String): Rect =
        composeRule.onNodeWithText(text, useUnmergedTree = true).fetchSemanticsNode().boundsInRoot

    /**
     * 在欄位的游標位置輸入文字，還沒取得焦點時先取得
     *
     * @param label 欄位的名稱
     * @param text 要輸入的文字
     */
    fun type(label: String, text: String) {
        findField(label).performTextInput(text)
    }

    /**
     * 以新的文字取代欄位的全部內容，還沒取得焦點時先取得
     *
     * @param label 欄位的名稱
     * @param text 新的文字
     */
    fun replaceText(label: String, text: String) {
        findField(label).performTextReplacement(text)
    }

    /**
     * 欄位目前顯示的內容，不含提示文字
     *
     * @param label 欄位的名稱
     * @return 顯示的文字
     */
    fun fieldText(label: String): String =
        findField(label).fetchSemanticsNode().config[SemanticsProperties.EditableText].text

    /**
     * 欄位是否有焦點
     *
     * @param label 欄位的名稱
     * @return 有焦點時為 `true`
     */
    fun isFocused(label: String): Boolean =
        findField(label).fetchSemanticsNode().config.getOrElse(SemanticsProperties.Focused) { false }

    /**
     * 等到欄位自動取得焦點
     *
     * @param label 欄位的名稱
     */
    fun waitUntilFocused(label: String) {
        composeRule.waitUntil(TIMEOUT_MILLIS) { isFocused(label) }
    }

    /**
     * 點擊欄位靠左的位置，用來確認點在文字前面時游標的位置
     *
     * @param label 欄位的名稱
     */
    fun tapFieldStart(label: String) {
        findField(label).performTouchInput { click(Offset(width * FIELD_START_RATIO, centerY)) }
    }

    /**
     * 按下鍵盤的動作鍵，例如「完成」
     *
     * @param label 目前輸入的欄位
     */
    fun pressImeAction(label: String) {
        findField(label).performImeAction()
        composeRule.waitForIdle()
    }

    /**
     * 按下鍵盤的「完成」這類結束輸入的動作鍵，等到鍵盤收起；鍵盤開著時，返回鍵只會收起鍵盤
     *
     * 鍵盤升起途中要求收起時，系統可能不理會，所以先等它出現；沒有螢幕鍵盤的裝置等到時間到為止
     *
     * @param label 目前輸入的欄位
     */
    fun finishTyping(label: String) {
        awaitKeyboard()
        pressImeAction(label)
        waitUntil { !isKeyboardShown() }
    }

    /**
     * 螢幕鍵盤是否顯示；模擬器接著實體鍵盤而且沒有設定顯示螢幕鍵盤時，一直是 `false`
     *
     * @return 任何一個視窗顯示鍵盤時為 `true`
     */
    fun isKeyboardShown(): Boolean = onMain {
        WindowInspector.getGlobalWindowViews().any { it.rootWindowInsets?.isVisible(WindowInsets.Type.ime()) == true }
    }

    /**
     * 等到螢幕鍵盤升起，而且畫面讓出鍵盤的高度之後不再移動；移動途中點擊會點到別的地方
     *
     * 沒有螢幕鍵盤的裝置等到時間到為止
     *
     * @param label 有焦點的欄位，要在可以上下捲動的內容裡
     */
    fun waitForKeyboard(label: String) {
        if (!awaitKeyboard()) return
        val content = findField(label)
            .onAncestors()
            .filterToOne(SemanticsMatcher.keyIsDefined(SemanticsProperties.VerticalScrollAxisRange))
        var layout: Pair<Int, Float>? = null
        var unchangedSince = SystemClock.uptimeMillis()
        composeRule.waitUntil(TIMEOUT_MILLIS) {
            val node = content.fetchSemanticsNode()
            val current = node.size.height to node.config[SemanticsProperties.VerticalScrollAxisRange].value()
            if (current != layout) {
                layout = current
                unchangedSince = SystemClock.uptimeMillis()
            }
            SystemClock.uptimeMillis() - unchangedSince >= SETTLED_MILLIS
        }
    }

    /**
     * 取得和焦點所在的欄位溝通的介面，用來逐鍵組字；對話框與 sheet 裡的欄位也可以
     *
     * 裝置的輸入法看到不是自己產生的組字時會結束它，所以先停用，關閉畫面時還原；
     * 單獨顯示的元件可以改用 [MockInputMethod]，不必更改裝置的設定
     *
     * @return 整個測試使用同一個，重新取得會中斷組字；要在 [onMain] 裡使用
     */
    fun openInputConnection(): InputConnection {
        inputMethods.disableAll()
        waitUntil { !isKeyboardShown() }
        composeRule.waitForIdle()
        val connection = onMain {
            WindowInspector
                .getGlobalWindowViews()
                .firstOrNull { it.hasWindowFocus() }
                ?.findFocus()
                ?.onCreateInputConnection(EditorInfo())
        }
        return assertNotNull(connection, "欄位沒有開始輸入")
    }

    /**
     * 在主執行緒執行
     *
     * @param T 結果的型別
     * @param block 要執行的工作
     * @return [block] 的結果
     */
    fun <T> onMain(block: () -> T): T = composeRule.runOnUiThread(block)

    /** 把直向的裝置轉成橫向，等到新的 Activity 顯示 */
    fun rotate() {
        isRotated = true
        recreating { uiAutomation.setRotation(UiAutomation.ROTATION_FREEZE_90) }
    }

    /** 從 [rotate] 的橫向轉回直向，等到新的 Activity 顯示 */
    fun rotateBack() {
        recreating { uiAutomation.setRotation(UiAutomation.ROTATION_FREEZE_0) }
    }

    /** 把系統從淺色切換成深色，等到新的 Activity 顯示 */
    fun switchToDark() {
        originalNightMode = runShellCommand("cmd uimode night").substringAfter(": ").trim()
        if (activity.resources.configuration.isNightModeActive) {
            recreating { runShellCommand("cmd uimode night no") }
        }
        recreating { runShellCommand("cmd uimode night yes") }
    }

    /**
     * 更改 App 語言，和系統設定裡的個別 App 語言相同，等到畫面以新的語言顯示；只能用在 `MainActivity`
     *
     * @param languageTag 語言代碼，例如 `en`；不可以是空字串
     */
    fun setAppLanguage(languageTag: String) {
        restoreAppLanguageOnClose()
        val change = { applyAppLocales(LocaleListCompat.forLanguageTags(languageTag)) }
        // 已經是這個語言時不會重建畫面
        if (activity.resources.configuration.locales[0] == Locale.forLanguageTag(languageTag)) {
            change()
        } else {
            recreating(change)
        }
    }

    /** 記下目前的 App 語言，關閉畫面時還原；測試從設定頁更改語言之前呼叫 */
    fun restoreAppLanguageOnClose() {
        if (originalAppLocales == null) originalAppLocales = onMain { AppCompatDelegate.getApplicationLocales() }
    }

    /**
     * 更改系統的字級，等到新的 Activity 顯示
     *
     * @param scale 字級的倍數，系統設定最大是 2
     */
    fun setFontScale(scale: Float) {
        if (originalFontScale == null) originalFontScale = runShellCommand("settings get system font_scale").trim()
        // 相同的字級不會重建畫面
        if (activity.resources.configuration.fontScale == scale) return
        recreating { runShellCommand("settings put system font_scale $scale") }
    }

    /**
     * 執行會重建 Activity 的操作，等到新的 Activity 顯示
     *
     * @param action 要執行的操作
     */
    fun recreating(action: () -> Unit) {
        val previous = activity
        action()
        composeRule.waitUntil(TIMEOUT_MILLIS) {
            activity.let { it !== previous && it.lifecycle.currentState == Lifecycle.State.RESUMED }
        }
        // 系統列的邊距可能比第一次排版晚到，內容會再往上縮一次
        composeRule.waitUntil(TIMEOUT_MILLIS) { hasNavigationBarInset() }
        composeRule.waitForIdle()
    }

    /** 以系統的返回操作返回 */
    fun goBack() {
        uiAutomation.performGlobalAction(AccessibilityService.GLOBAL_ACTION_BACK)
        composeRule.waitForIdle()
    }

    /**
     * 等到系統的畫面 (例如驗證畫面) 蓋在 App 上面而且不再變動，之後的返回操作才會送到系統的畫面
     *
     * 不看 App 的視窗有沒有焦點：旋轉後新的視窗還沒有取得焦點，系統也會先收起自己的畫面再重新顯示
     *
     * @param previousWindowId 前一個系統畫面的視窗；有給時等到換成別的視窗，正在收起的舊畫面不算
     * @return 目前系統畫面的視窗
     * @throws java.util.concurrent.TimeoutException 畫面一直在變動時
     */
    fun waitForSystemScreen(previousWindowId: Int? = null): Int {
        var windowId: Int? = null
        val isShown = {
            windowId = systemWindowId()
            windowId != null && windowId != previousWindowId
        }
        composeRule.waitUntil(TIMEOUT_MILLIS) { isShown() }
        uiAutomation.waitForIdle(SETTLED_MILLIS, TIMEOUT_MILLIS)
        composeRule.waitUntil(TIMEOUT_MILLIS) { isShown() }
        return checkNotNull(windowId)
    }

    /**
     * 以返回鍵取消蓋在 App 上面的系統畫面
     *
     * 系統畫面帶出鍵盤時 (例如 Android 12 的 PIN 驗證)，返回鍵先收起鍵盤，再按一次才會取消
     */
    fun cancelSystemScreen() {
        if (isKeyboardWindowShown()) {
            goBack()
            composeRule.waitUntil(TIMEOUT_MILLIS) { !isKeyboardWindowShown() }
        }
        goBack()
    }

    /** 讓 App 進入背景，直到 [returnToForeground]；行程會延後判斷，太早回來的話，App 收不到進入背景與回到前景 */
    fun moveToBackground() {
        scenario.moveToState(Lifecycle.State.CREATED)
        val processLifecycle = ProcessLifecycleOwner.get().lifecycle
        composeRule.waitUntil(TIMEOUT_MILLIS) { processLifecycle.currentState == Lifecycle.State.CREATED }
    }

    /** 回到前景 */
    fun returnToForeground() {
        scenario.moveToState(Lifecycle.State.RESUMED)
        composeRule.waitForIdle()
    }

    /**
     * 畫面左側邊緣中間的顏色；內容都有左右邊距，所以是背景的顏色
     *
     * @return 實際顯示的顏色
     */
    fun backgroundColor(): Color {
        val pixels = composeRule.onRoot().captureToImage().toPixelMap()
        return pixels[1, pixels.height / 2]
    }

    /**
     * 確認每個可以點擊的元素都夠大、沒有和旁邊的擠在一起，而且朗讀得出名稱；可以捲動時逐段確認到最下面
     *
     * 其他內容也要是 TalkBack 會停留的元素，才會依畫面的順序朗讀
     *
     * 從目前的位置往下確認，清單要先停在最上面；結束時停在最下面
     */
    fun assertTouchTargets() {
        composeRule.waitForIdle()
        assertPlacedTouchTargets()
        while (scrollForward()) assertPlacedTouchTargets()
    }

    /**
     * 確認一段文字捲動得到，而且完整顯示；相同的文字有很多個時，每一個都不能截斷
     *
     * @param text 完整的文字，要短到一個畫面放得下；只提供朗讀的文字沒有排版結果，會當作找不到
     */
    fun assertNotTruncated(text: String) {
        val matcher = hasText(text) and SemanticsMatcher.keyIsDefined(SemanticsActions.GetTextLayoutResult)
        val matches = composeRule.onAllNodes(matcher, useUnmergedTree = true)
        // 清單只建立看得到的列，要先捲動才找得到
        if (matches.fetchSemanticsNodes().isEmpty() && exists(isVerticalList)) scrollListTo(text)
        val nodes = matches.fetchSemanticsNodes()
        assertTrue(nodes.isNotEmpty(), "畫面上沒有「$text」")
        nodes.forEach { node ->
            val layout = node.readTextLayout()
            assertFalse(layout.isTruncated, "「$text」沒有完整顯示，範圍是 ${layout.size}")
        }

        val first = matches.onFirst()
        if (nodes.first().ancestors().any { SemanticsActions.ScrollBy in it.config }) first.performScrollTo()
        val shown = first.assertIsDisplayed().fetchSemanticsNode()
        val whole = shown.readTextLayout().textBounds.translate(shown.positionInRoot)
        assertTrue(shown.boundsInRoot.encloses(whole), "「$text」的範圍是 $whole，只看得到 ${shown.boundsInRoot}")
    }

    /**
     * 確認數字欄位捲動得到，而且寬度放得下目前的內容；單行欄位放不下時只會捲動，排版結果不會回報截斷
     *
     * @param label 欄位的名稱；單位的寬度沒有扣除，所以只能用在沒有單位的欄位
     */
    fun assertFieldNotTruncated(label: String) {
        val node = findField(label).performScrollTo().assertIsDisplayed().fetchSemanticsNode()
        val layout = node.readTextLayout()
        val textWidth = layout.getLineRight(0) - layout.getLineLeft(0)
        val available = node.size.width - with(node.layoutInfo.density) { FIELD_PADDING.toPx() } * 2
        assertTrue(textWidth <= available + ROUNDING_PIXELS, "「$label」的內容寬 $textWidth，欄位只有 $available")
    }

    /** 關閉畫面，還原 App 語言、旋轉、深色模式、字級與輸入法 */
    override fun close() {
        try {
            // 語言由開著的 Activity 設定，關閉之後就還原不了
            scenario.use { originalAppLocales?.let(::applyAppLocales) }
        } finally {
            restoreDeviceSettings()
        }
    }

    /** 還原旋轉、深色模式、字級與輸入法；沒有改過的不處理 */
    private fun restoreDeviceSettings() {
        inputMethods.restore()
        if (isRotated) {
            uiAutomation.setRotation(UiAutomation.ROTATION_FREEZE_0)
            uiAutomation.setRotation(UiAutomation.ROTATION_UNFREEZE)
        }
        originalNightMode?.let { runShellCommand("cmd uimode night $it") }
        originalFontScale?.let {
            val isUnset = it == NO_SETTING
            runShellCommand("settings ${if (isUnset) "delete system font_scale" else "put system font_scale $it"}")
        }
    }

    /**
     * 蓋在 App 上面的系統視窗
     *
     * @return 視窗編號；讀不到視窗，或最上面是 App 自己的視窗時為 `null`
     */
    private fun systemWindowId(): Int? {
        val root = uiAutomation.rootInActiveWindow ?: return null
        val activePackage = root.packageName ?: return null
        val appPackage = InstrumentationRegistry.getInstrumentation().targetContext.packageName
        return root.windowId.takeIf { activePackage.toString() != appPackage }
    }

    /**
     * 鍵盤的視窗是否顯示中，包含系統畫面帶出的鍵盤
     *
     * @return 正在顯示時為 `true`
     */
    private fun isKeyboardWindowShown(): Boolean {
        // 沒有這個旗標時，讀不到 App 以外的視窗
        uiAutomation.serviceInfo = uiAutomation.serviceInfo.apply {
            flags = flags or AccessibilityServiceInfo.FLAG_RETRIEVE_INTERACTIVE_WINDOWS
        }
        return uiAutomation.windows.any { it.type == AccessibilityWindowInfo.TYPE_INPUT_METHOD }
    }

    /**
     * 目前的 Activity 是否已經收到導覽列的邊距
     *
     * @return 導覽列在任何一側佔有空間時為 `true`
     */
    private fun hasNavigationBarInset(): Boolean {
        val insets = activity.window.decorView.rootWindowInsets
            ?.getInsets(WindowInsets.Type.navigationBars())
        return insets != null && insets != Insets.NONE
    }

    /**
     * 設定 App 語言
     *
     * @param locales 新的語言；空清單代表跟隨系統
     */
    private fun applyAppLocales(locales: LocaleListCompat) {
        onMain { AppCompatDelegate.setApplicationLocales(locales) }
    }

    /**
     * 目前有沒有符合條件的元素
     *
     * @param matcher 要找的條件
     * @return 任何一個視窗裡有時為 `true`
     */
    private fun exists(matcher: SemanticsMatcher): Boolean =
        composeRule.onAllNodes(matcher).fetchSemanticsNodes(atLeastOneRootRequired = false).isNotEmpty()

    /**
     * 找出一個輸入欄位
     *
     * @param label 欄位朗讀的名稱
     * @return 唯一的欄位
     */
    private fun findField(label: String): SemanticsNodeInteraction =
        composeRule.onNode(hasSetTextAction() and hasContentDescription(label))

    /**
     * 等到螢幕鍵盤顯示，或時間到為止
     *
     * @return 鍵盤顯示時為 `true`
     */
    private fun awaitKeyboard(): Boolean {
        val deadline = SystemClock.uptimeMillis() + KEYBOARD_MILLIS
        while (!isKeyboardShown()) {
            if (SystemClock.uptimeMillis() >= deadline) return false
            SystemClock.sleep(POLL_MILLIS)
        }
        return true
    }

    /**
     * 找出有這段文字的按鈕；標題的文字可能相同，所以只看可以點擊的
     *
     * @param text 按鈕的文字
     * @return 唯一的按鈕
     */
    private fun findButton(text: String): SemanticsNodeInteraction =
        composeRule.onAllNodesWithText(text).filterToOne(hasClickAction())

    /** 確認目前已經排進畫面的每個觸控目標與看得到的內容；捲動到外面的觸控目標也算 */
    private fun assertPlacedTouchTargets() {
        val targets = composeRule
            .onAllNodes(hasClickAction())
            .fetchSemanticsNodes()
            .filter { it.layoutInfo.isPlaced }
            .map(::TouchTarget)
        assertTrue(targets.isNotEmpty(), "畫面上沒有可以點擊的元素")
        val problems = targets.flatMap { target -> target.findProblems(targets).map { "$target：$it" } }
        assertTrue(problems.isEmpty(), problems.joinToString("\n", prefix = "不合格的觸控目標：\n"))
        assertEquals(emptyList(), contentWithoutScreenReaderStop(), "TalkBack 不會停留在這些內容")
    }

    /**
     * 把最上層視窗的直向捲動區往下捲；不捲滿一個畫面，落在邊界上的元素才會完整出現
     *
     * @return 沒有可以捲動的內容，或已經在最下面時為 `false`
     */
    private fun scrollForward(): Boolean {
        val scrollers = composeRule.onAllNodes(isVerticalScroller)
        if (scrollers.fetchSemanticsNodes().isEmpty()) return false
        val scroller = scrollers.onLast()
        val previous = scroller.fetchSemanticsNode()
        val previousOffset = previous.config[SemanticsProperties.VerticalScrollAxisRange].value()
        scroller.performSemanticsAction(SemanticsActions.ScrollBy) { scrollBy ->
            scrollBy(0f, previous.size.height * SCROLL_STEP_RATIO)
        }
        composeRule.waitForIdle()
        val offset = scroller.fetchSemanticsNode().config[SemanticsProperties.VerticalScrollAxisRange].value()
        return offset != previousOffset
    }

    /**
     * 讀取文字的排版結果
     *
     * @receiver 顯示文字的節點
     * @return 目前的排版結果
     */
    private fun SemanticsNode.readTextLayout(): TextLayoutResult {
        val results = mutableListOf<TextLayoutResult>()
        onMain { config[SemanticsActions.GetTextLayoutResult].action?.invoke(results) }
        return results.single()
    }

    /** 等待的時間與操作的位置 */
    private companion object {

        /** 等待條件成立的上限 */
        const val TIMEOUT_MILLIS = 10_000L

        /** 等裝置的鍵盤顯示的上限 */
        const val KEYBOARD_MILLIS = 3_000L

        /** 兩次檢查之間的時間 */
        const val POLL_MILLIS = 50L

        /** 確認沒有出現時等待的時間，比通知延後的一秒長 */
        const val QUIET_MILLIS = 2_000L

        /** 畫面多久沒有變動才算顯示完成 */
        const val SETTLED_MILLIS = 500L

        /** 點擊欄位開頭時，離左側的距離佔寬度的比例 */
        const val FIELD_START_RATIO = 0.1f

        /** 每次往下捲動的距離佔捲動區高度的比例 */
        const val SCROLL_STEP_RATIO = 0.75f

        /** 數字欄位左右的內距 */
        val FIELD_PADDING = 12.dp

        /** `settings get` 沒有值時的輸出 */
        const val NO_SETTING = "null"

        /** sheet 上緣到把手中間的距離 */
        val SHEET_HANDLE_OFFSET = 24.dp

        /** 直向的清單；橫向捲動的分類不算 */
        val isVerticalList =
            hasScrollToNodeAction() and SemanticsMatcher.keyIsDefined(SemanticsProperties.VerticalScrollAxisRange)

        /** 可以上下捲動的內容，清單與捲動的欄都算 */
        val isVerticalScroller = SemanticsMatcher.keyIsDefined(SemanticsProperties.VerticalScrollAxisRange) and
            SemanticsMatcher.keyIsDefined(SemanticsActions.ScrollBy)

        /** 分頁列的項目 */
        val isTab = SemanticsMatcher.expectValue(SemanticsProperties.Role, Role.Tab)
    }
}

/**
 * 一個可以點擊的元素
 *
 * Compose 會把較小的元素的觸控範圍補到 48 dp，所以除了大小，也要看補上的部分有沒有和旁邊的元素重疊
 *
 * @property node 合併子元素之後的節點
 */
private class TouchTarget(private val node: SemanticsNode) {

    /** 最小尺寸的像素 */
    private val minimumSize = with(node.layoutInfo.density) { minimumTouchSize.toPx() }

    /** 可以重疊的像素 */
    private val overlapTolerance = with(node.layoutInfo.density) { touchOverlapTolerance.toPx() }

    /** 版面的範圍，包含捲動到外面的部分 */
    private val layout = Rect(node.positionInRoot, node.size.toSize())

    /** 由中心補到最小尺寸的範圍 */
    private val expanded = layout.center.let { center ->
        val halfWidth = maxOf(layout.width, minimumSize) / 2
        val halfHeight = maxOf(layout.height, minimumSize) / 2
        Rect(center.x - halfWidth, center.y - halfHeight, center.x + halfWidth, center.y + halfHeight)
    }

    /** 直向的捲動區；沒有時為 `null` */
    private val verticalScroller =
        node.ancestors().firstOrNull { SemanticsProperties.VerticalScrollAxisRange in it.config }

    /** 是否有一部分捲動到外面，這時實際的觸控範圍也被裁切 */
    private val isCutByScrolling = node
        .ancestors()
        .filter {
            SemanticsProperties.VerticalScrollAxisRange in it.config ||
                SemanticsProperties.HorizontalScrollAxisRange in it.config
        }.any { !it.boundsInRoot.encloses(layout) }

    /** 朗讀得出的文字、說明與狀態；欄位裡輸入的內容不能代替名稱 */
    private val names = listOf(
        node.config
            .getOrNull(SemanticsProperties.Text)
            .orEmpty()
            .map { it.text },
        node.config.getOrNull(SemanticsProperties.ContentDescription).orEmpty(),
        listOfNotNull(node.config.getOrNull(SemanticsProperties.StateDescription)),
    ).flatten().filter { it.isNotBlank() }

    /**
     * 找出這個元素不合格的地方
     *
     * @param targets 同時出現的全部觸控目標
     * @return 每一項的說明；合格時是空的
     */
    fun findProblems(targets: List<TouchTarget>): List<String> = buildList {
        val touch = node.touchBoundsInRoot
        if (!isCutByScrolling && minOf(touch.width, touch.height) < minimumSize - ROUNDING_PIXELS) {
            add("觸控範圍只有 ${describe(touch)}")
        }
        if (minOf(layout.width, layout.height) < minimumSize - ROUNDING_PIXELS) {
            targets.filter { overlaps(it) }.forEach { add("只有 ${describe(layout)}，補到最小尺寸時和 $it 重疊") }
        }
        if (names.isEmpty()) add("沒有文字、說明或狀態")
    }

    /**
     * 兩個元素補到最小尺寸之後是否重疊
     *
     * 列裡面的按鈕與 sheet 後面的遮罩本來就疊在一起；固定的按鈕會蓋住捲動的內容，但兩者不在同一個捲動區
     *
     * @param other 另一個元素
     * @return 重疊超過容許的範圍時為 `true`
     */
    private fun overlaps(other: TouchTarget): Boolean {
        val isSameArea = node.root === other.node.root && verticalScroller?.id == other.verticalScroller?.id
        if (!isSameArea || layout.encloses(other.layout) || other.layout.encloses(layout)) return false
        val shared = expanded.intersect(other.expanded)
        return minOf(shared.width, shared.height) > overlapTolerance
    }

    /**
     * 換算成 dp 的大小
     *
     * @param rect 像素的範圍
     * @return 例如「40 x 32 dp」
     */
    private fun describe(rect: Rect): String {
        val density = node.layoutInfo.density.density
        return "%.0f x %.0f dp".format(Locale.ROOT, rect.width / density, rect.height / density)
    }

    /**
     * 失敗訊息用來辨認元素的文字
     *
     * @return 朗讀的內容；沒有時是標記、角色與位置
     */
    override fun toString(): String = if (names.isNotEmpty()) {
        "「${names.joinToString()}」"
    } else {
        val tag = node.config.getOrNull(SemanticsProperties.TestTag)
        "沒有名稱的元素 (標記 $tag、角色 ${node.config.getOrNull(SemanticsProperties.Role)}、位置 $layout)"
    }
}

/**
 * 由內而外列出外層的節點
 *
 * @receiver 起點，不包含在結果裡
 * @return 到最外層為止的節點
 */
private fun SemanticsNode.ancestors(): Sequence<SemanticsNode> = generateSequence(parent) { it.parent }

/**
 * 是否完整包含另一個範圍，忽略像素的誤差
 *
 * @receiver 外側的範圍
 * @param other 內側的範圍
 * @return 完整包含時為 `true`
 */
private fun Rect.encloses(other: Rect): Boolean =
    left <= other.left + ROUNDING_PIXELS && top <= other.top + ROUNDING_PIXELS &&
        right >= other.right - ROUNDING_PIXELS && bottom >= other.bottom - ROUNDING_PIXELS
