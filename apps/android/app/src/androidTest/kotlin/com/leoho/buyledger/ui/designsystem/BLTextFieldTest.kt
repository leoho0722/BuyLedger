package com.leoho.buyledger.ui.designsystem

import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.autofill.ContentDataType
import androidx.compose.ui.autofill.ContentType
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Rect
import androidx.compose.ui.semantics.SemanticsConfiguration
import androidx.compose.ui.semantics.SemanticsProperties
import androidx.compose.ui.test.assertIsDisplayed
import androidx.compose.ui.test.assertIsNotDisplayed
import androidx.compose.ui.test.click
import androidx.compose.ui.test.hasContentDescription
import androidx.compose.ui.test.hasSetTextAction
import androidx.compose.ui.test.junit4.v2.createEmptyComposeRule
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.performScrollTo
import androidx.compose.ui.test.performTouchInput
import com.leoho.buyledger.testing.MockInputMethod
import com.leoho.buyledger.testing.ScreenDriver
import com.leoho.buyledger.testing.assertFullyShownBelow
import com.leoho.buyledger.testing.useSavedState
import org.junit.Rule
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertNotEquals
import kotlin.test.assertTrue

/** 測試文字欄位取得焦點時的游標、注音組字、收起鍵盤、朗讀的內容與錯誤出現時的捲動 */
class BLTextFieldTest {

    /** 讀取畫面內容的規則 */
    @get:Rule(order = 0)
    val composeRule = createEmptyComposeRule()

    /** 顯示欄位的畫面 */
    @get:Rule(order = 1)
    val component = ComponentRule(composeRule)

    /** 欄位的值，由呼叫端持有 */
    private var text by mutableStateOf("林書宇")

    /** 代替裝置的輸入法，逐鍵組字時使用 */
    private val inputMethod = MockInputMethod()

    // spectra-scenario: text-input-ergonomics / Typing appends to an existing name
    /** 驗證點選欄位左側時游標仍在最後，輸入的文字接在原文後面 */
    @Test
    fun focus_從左側點選有文字的欄位_游標在尾端() {
        // Given
        val screen = showField()

        // When
        screen.tapFieldStart(LABEL)
        screen.type(LABEL, "小姐")

        // Then
        assertEquals("林書宇小姐", screen.fieldText(LABEL))
        assertEquals("林書宇小姐", text)
    }

    // spectra-scenario: text-input-ergonomics / Multi-line notes continue at the end
    /** 驗證點選多行文字的第一行時，輸入的文字接在最後一行 */
    @Test
    fun focus_點多行文字的第一行_游標在最後一行尾端() {
        // Given
        text = "第一行\n第二行"
        val screen = showField(lineCount = 4)

        // When
        composeRule
            .onNode(hasSetTextAction() and hasContentDescription(LABEL))
            .performTouchInput { click(Offset(width * 0.1f, height * 0.25f)) }
        screen.type(LABEL, "接續")

        // Then
        assertEquals("第一行\n第二行接續", screen.fieldText(LABEL))
    }

    // spectra-scenario: text-input-ergonomics / A later tap leaves caret placement to the system
    /** 驗證已經有焦點時再點左側，游標移到點選的位置，不再跳到最後 */
    @Test
    fun tap_已經聚焦再點左側_游標移到點選的位置() {
        // Given
        text = LONG_NAME
        val screen = showField()
        screen.tapFieldStart(LABEL)
        composeRule.waitForIdle()

        // When
        // 間隔夠久才不會算成點兩下
        composeRule.mainClock.advanceTimeBy(TAP_INTERVAL_MILLIS)
        screen.tapFieldStart(LABEL)
        screen.type(LABEL, "小")

        // Then
        val editedText = screen.fieldText(LABEL)
        assertEquals(LONG_NAME, editedText.replace("小", ""))
        assertFalse(editedText.endsWith("小"), "游標仍在最後：$editedText")
    }

    /** 驗證游標在中間時逐鍵組字，文字插入在游標的位置，選字後游標也不跳到最後 */
    @Test
    fun compose_游標不在尾端時組字_插入在游標處() {
        // Given
        val screen = showField(inputMethod = inputMethod)
        screen.tapFieldStart(LABEL)
        val input = ImeInput(composeRule, screen, inputMethod.waitForConnection(screen), LABEL) { text }
        input.enter("林書宇") { setSelection(1, 1) }

        // When／Then
        input.enter("林ㄒ書宇") { setComposingText("ㄒ", 1) }
        input.enter("林ㄒㄧ書宇") { setComposingText("ㄒㄧ", 1) }
        input.enter("林ㄒㄧㄠˇ書宇") { setComposingText("ㄒㄧㄠˇ", 1) }
        input.enter("林小書宇") { commitText("小", 1) }
        assertEquals("林小", input.textBeforeCursor)
    }

    // spectra-scenario: text-input-ergonomics / Phonetic composition is not interrupted
    /** 驗證游標在最後時逐鍵組字、刪除一個注音再重新選字，原文與選定的字都保留 */
    @Test
    fun compose_游標在尾端時組字_保留原文並接上選定的字() {
        // Given
        val screen = showField(inputMethod = inputMethod)
        screen.tapFieldStart(LABEL)
        val input = ImeInput(composeRule, screen, inputMethod.waitForConnection(screen), LABEL) { text }

        // When／Then
        input.enter("林書宇ㄒ") { setComposingText("ㄒ", 1) }
        input.enter("林書宇ㄒㄧㄠ") { setComposingText("ㄒㄧㄠ", 1) }
        input.enter("林書宇ㄒㄧ") { setComposingText("ㄒㄧ", 1) }
        input.enter("林書宇ㄒㄧㄠˇ") { setComposingText("ㄒㄧㄠˇ", 1) }
        input.enter("林書宇小") { commitText("小", 1) }

        // 畫面還沒更新就連續輸入
        input.enter("林書宇小姐") {
            setComposingText("ㄐㄧ", 1)
            setComposingText("ㄐㄧㄝˇ", 1)
            commitText("姐", 1)
        }
    }

    // spectra-scenario: keyboard-dismissal-paths / Standard keyboard dismisses on return
    /** 驗證按下「完成」後清除焦點並收起鍵盤，文字不變 */
    @Test
    fun imeAction_按完成_收起鍵盤() {
        // Given
        val screen = showField()
        screen.tapFieldStart(LABEL)
        assertTrue(screen.isFocused(LABEL))

        // When
        screen.finishTyping(LABEL)

        // Then
        assertFalse(screen.isFocused(LABEL))
        assertEquals("林書宇", screen.fieldText(LABEL))
    }

    /** 驗證輸入中旋轉後，文字、游標與焦點都和旋轉前相同 */
    @Test
    fun rotate_游標在中間時旋轉_保留文字游標與焦點() {
        // Given
        val screen = showField(inputMethod = inputMethod)
        screen.tapFieldStart(LABEL)
        ImeInput(composeRule, screen, inputMethod.waitForConnection(screen), LABEL) { text }
            .enter("林書宇") { setSelection(1, 1) }

        // When
        screen.rotate()

        // Then
        assertTrue(screen.isFocused(LABEL))
        screen.type(LABEL, "小")
        assertEquals("林小書宇", screen.fieldText(LABEL))
    }

    /** 驗證其他地方改變了值時顯示新的值，接著輸入的文字接在後面 */
    @Test
    fun value_輸入中由其他地方改變_顯示新的值() {
        // Given
        val screen = showField()
        screen.type(LABEL, "小姐")

        // When
        screen.onMain { text = "陳美玲" }

        // Then
        assertEquals("陳美玲", screen.fieldText(LABEL))
        screen.type(LABEL, "小姐")
        assertEquals("陳美玲小姐", text)
    }

    /** 驗證錯誤訊息由欄位朗讀，而且畫面上看得到 */
    @Test
    fun error_有錯誤訊息_欄位朗讀原因() {
        // Given／When
        val screen = component.show {
            BLTextField(text, onValueChange = {}, label = LABEL, supportingText = "已經有相同的名稱", isError = true)
        }

        // Then
        assertEquals("已經有相同的名稱", readField()[SemanticsProperties.Error])
        assertTrue(screen.isShown("已經有相同的名稱"))
    }

    /** 驗證字級兩倍、欄位在畫面外時出現錯誤，輸入框與下方的原因都捲到看得到的位置 */
    @Test
    fun error_說明在畫面外出現_捲到輸入框與說明() {
        // Given
        var error by mutableStateOf<String?>(null)
        val screen = component.show(fontScale = 2f) { FieldAboveLongContent(error, isError = error != null) }
        composeRule.onNodeWithText(LAST_ROW).performScrollTo().assertIsDisplayed()

        // When
        screen.onMain { error = "已經有相同的名稱" }
        composeRule.waitForIdle()

        // Then
        composeRule.assertFullyShownBelow("已經有相同的名稱", header = Rect.Zero)
        composeRule.assertFullyShownBelow(text, header = Rect.Zero)
    }

    /** 驗證還原的欄位沒有錯誤，之後再次出現和終止之前相同的錯誤，仍會捲到說明 */
    @Test
    fun error_還原之後再次出現相同的錯誤_捲到說明() {
        // Given
        var error by mutableStateOf<String?>("已經有相同的名稱")
        val screen = component.show { FieldAboveLongContent(error, isError = error != null) }
        composeRule.onNodeWithText("已經有相同的名稱").assertIsDisplayed()
        screen.activity.useSavedState { error = null }
        screen.rotate()
        composeRule.onNodeWithText(LAST_ROW).performScrollTo().assertIsDisplayed()

        // When
        screen.onMain { error = "已經有相同的名稱" }
        composeRule.waitForIdle()

        // Then
        composeRule.onNodeWithText("已經有相同的名稱").assertIsDisplayed()
    }

    /** 驗證不是錯誤的說明出現時，畫面停在使用者捲動到的位置 */
    @Test
    fun supportingText_一般說明在畫面外出現_不捲動() {
        // Given
        var note by mutableStateOf<String?>(null)
        val screen = component.show { FieldAboveLongContent(note, isError = false) }
        composeRule.onNodeWithText(LAST_ROW).performScrollTo().assertIsDisplayed()

        // When
        screen.onMain { note = "名稱會顯示在訂單上" }
        composeRule.waitForIdle()

        // Then
        composeRule.onNodeWithText("名稱會顯示在訂單上").assertIsNotDisplayed()
    }

    /** 驗證隱藏內容的欄位標示成密碼，朗讀不到原文 */
    @Test
    fun secret_隱藏內容_讀不到原文() {
        // Given／When
        val screen = component.show { BLTextField(text, onValueChange = {}, label = LABEL, isSecret = true) }

        // Then
        assertTrue(SemanticsProperties.Password in readField())
        assertNotEquals("林書宇", screen.fieldText(LABEL))
    }

    /** 驗證有指定內容的欄位宣告可以自動填入姓名，沒有指定時明確停用自動填入 */
    @Test
    fun contentType_有沒有指定_宣告內容或停用自動填入() {
        // Given
        var contentType by mutableStateOf<ContentType?>(ContentType.PersonFullName)
        component.show { BLTextField(text, onValueChange = {}, label = LABEL, contentType = contentType) }
        assertEquals(ContentType.PersonFullName, readField()[SemanticsProperties.ContentType])

        // When
        composeRule.runOnUiThread { contentType = null }

        // Then
        assertEquals(ContentDataType.None, readField()[SemanticsProperties.ContentDataType])
    }

    /**
     * 欄位在最上面、放不進一個畫面的內容
     *
     * @param supportingText 欄位下方的說明；沒有時為 `null`
     * @param isError 說明是不是錯誤
     */
    @Composable
    private fun FieldAboveLongContent(supportingText: String?, isError: Boolean) {
        Column(Modifier.fillMaxSize().verticalScroll(rememberScrollState())) {
            BLTextField(
                value = text,
                onValueChange = { text = it },
                label = LABEL,
                supportingText = supportingText,
                isError = isError,
            )
            repeat(ROW_COUNT) { Text("Row $it") }
        }
    }

    /**
     * 顯示一個欄位，輸入的文字存進 [text]
     *
     * @param lineCount 行數
     * @param inputMethod 代替裝置的輸入法；`null` 表示使用裝置的
     * @return 操作畫面的物件
     */
    private fun showField(lineCount: Int = 1, inputMethod: MockInputMethod? = null): ScreenDriver {
        val field = @Composable {
            Column {
                BLTextField(
                    value = text,
                    onValueChange = { text = it },
                    label = LABEL,
                    minLines = lineCount,
                    maxLines = lineCount,
                )
            }
        }
        return component.show { inputMethod?.Content(field) ?: field() }
    }

    /**
     * 讀取欄位朗讀的內容
     *
     * @return 欄位的語意
     */
    private fun readField(): SemanticsConfiguration =
        composeRule.onNode(hasContentDescription(LABEL)).fetchSemanticsNode().config

    /** 測試共用的內容 */
    private companion object {

        /** 欄位的名稱 */
        const val LABEL = "客戶名稱"

        /** 夠長的文字，點選左側時一定不在最後 */
        const val LONG_NAME = "林書宇的媽媽的同事"

        /** 欄位下方的列數，任何測試裝置都放不下 */
        const val ROW_COUNT = 100

        /** 最後一列的文字 */
        const val LAST_ROW = "Row ${ROW_COUNT - 1}"

        /** 兩次點選的間隔 */
        const val TAP_INTERVAL_MILLIS = 1_000L
    }
}
