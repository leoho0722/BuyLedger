package com.leoho.buyledger.ui.designsystem

import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.compose.ui.test.junit4.v2.createEmptyComposeRule
import com.leoho.buyledger.R
import com.leoho.buyledger.testing.FakeInputMethod
import com.leoho.buyledger.testing.ScreenDriver
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertTrue
import org.junit.Rule

/** 測試搜尋欄取得焦點時的游標、注音組字、清除與收起鍵盤 */
class BLSearchFieldTest {

    /** 讀取畫面內容的規則 */
    @get:Rule(order = 0)
    val composeRule = createEmptyComposeRule()

    /** 顯示搜尋欄的畫面 */
    @get:Rule(order = 1)
    val component = ComponentRule(composeRule)

    /** 搜尋的文字，由呼叫端持有 */
    private var query by mutableStateOf("林")

    // spectra-scenario: text-input-ergonomics / Search query continues at the end
    // spectra-scenario: text-input-ergonomics / List search query continues at the end
    /** 驗證收起鍵盤後再點選左側，輸入的文字仍接在原本的搜尋文字後面 */
    @Test
    fun focus_從左側點選有文字的搜尋欄_游標在尾端() {
        // Given
        query = "保"
        val screen = showField()
        screen.type(LABEL, "養")
        screen.pressImeAction(LABEL)

        // When
        screen.tapFieldStart(LABEL)
        screen.type(LABEL, "品")

        // Then
        assertEquals("保養品", screen.fieldText(LABEL))
        assertEquals("保養品", query)
    }

    /** 驗證逐鍵組字不中斷，選字後游標在新的字後面，可以接著輸入 */
    @Test
    fun compose_逐鍵組字_游標在選定的字之後() {
        // Given
        val inputMethod = FakeInputMethod()
        val screen = component.show { inputMethod.Content { SearchField() } }
        screen.tapFieldStart(LABEL)
        val input = ImeInput(composeRule, screen, inputMethod.waitForConnection(screen), LABEL) { query }

        // When／Then
        input.enter("林ㄕ") { setComposingText("ㄕ", 1) }
        input.enter("林ㄕㄨ") { setComposingText("ㄕㄨ", 1) }
        input.enter("林書") { commitText("書", 1) }
        assertEquals("林書", input.textBeforeCursor)
        input.enter("林書ㄩˇ") { setComposingText("ㄩˇ", 1) }
        input.enter("林書宇") { commitText("宇", 1) }
    }

    /** 驗證按下搜尋鍵後清除焦點並收起鍵盤，搜尋的文字不變 */
    @Test
    fun imeAction_按搜尋鍵_收起鍵盤並保留文字() {
        // Given
        val screen = showField()
        screen.type(LABEL, "書宇")
        assertTrue(screen.isFocused(LABEL))

        // When
        screen.finishTyping(LABEL)

        // Then
        assertFalse(screen.isFocused(LABEL))
        assertEquals("林書宇", query)
    }

    /** 驗證清除按鈕只在有文字時出現，按下後清空而且可以繼續輸入 */
    @Test
    fun clear_有文字時按清除_清空並保留焦點() {
        // Given
        val screen = showField()
        screen.tapFieldStart(LABEL)
        val clearLabel = screen.string(R.string.orders_filter_button_clear_search)

        // When
        screen.clickDescription(clearLabel)

        // Then
        assertEquals("", screen.fieldText(LABEL))
        assertEquals("", query)
        assertFalse(screen.isDescribed(clearLabel))
        assertTrue(screen.isFocused(LABEL))
    }

    /**
     * 顯示搜尋欄，輸入的文字存進 [query]
     *
     * @return 操作畫面的物件
     */
    private fun showField(): ScreenDriver = component.show { SearchField() }

    /** 輸入的文字存進 [query] 的搜尋欄 */
    @Composable
    private fun SearchField() {
        BLSearchField(query, onQueryChange = { query = it }, placeholder = LABEL)
    }

    /** 測試共用的名稱 */
    private companion object {

        /** 搜尋欄的提示，也是朗讀的名稱 */
        const val LABEL = "搜尋訂單"
    }
}
