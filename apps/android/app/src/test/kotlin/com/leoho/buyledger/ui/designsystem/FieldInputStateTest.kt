package com.leoho.buyledger.ui.designsystem

import androidx.compose.ui.text.TextRange
import androidx.compose.ui.text.input.TextFieldValue
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertNull
import kotlin.test.assertTrue

/** 測試輸入欄位持有的文字、游標、組字與焦點 */
class FieldInputStateTest {

    /** 驗證取得焦點時游標移到最後，之後才回報的舊游標不採用 */
    @Test
    fun edit_取得焦點後回報點選的位置_游標留在最後() {
        // Given
        val state = TextInputState("林書宇")
        state.edit(TextFieldValue("林書宇", TextRange(0)))

        // When
        state.focusChanged(true)
        val sentValue = state.edit(TextFieldValue("林書宇", TextRange(1)))

        // Then
        assertNull(sentValue)
        assertEquals(TextRange(3), state.fieldValue.selection)
    }

    /** 驗證取得焦點一段時間之後，游標由使用者決定 */
    @Test
    fun edit_已經有焦點再移動游標_採用新的位置() {
        // Given
        val state = TextInputState("林書宇")
        state.focusChanged(true)
        state.focusSettled()

        // When
        val sentValue = state.edit(TextFieldValue("林書宇", TextRange(1)))

        // Then
        assertNull(sentValue)
        assertEquals(TextRange(1), state.fieldValue.selection)
    }

    /** 驗證組字期間讀回較早的文字時，組字的範圍與後面的文字都不變 */
    @Test
    fun receive_組字期間讀回較早的文字_不中斷組字() {
        // Given
        val state = TextInputState("")
        val composing = TextFieldValue("ㄋㄧ", TextRange(2), composition = TextRange(0, 2))
        state.edit(TextFieldValue("ㄋ", TextRange(1), composition = TextRange(0, 1)))
        state.edit(composing)

        // When
        listOf("", "ㄋ", "ㄋㄧ").forEach(state::receive)

        // Then
        assertEquals(composing, state.fieldValue)
    }

    /** 驗證其他地方改變文字時取代內容，游標在最後 */
    @Test
    fun receive_由其他地方改變_取代文字而且游標在最後() {
        // Given
        val state = TextInputState("保養")

        // When
        state.receive("保養品")

        // Then
        assertEquals(TextFieldValue("保養品", TextRange(3)), state.fieldValue)
    }

    /** 驗證數字欄位清空之後，以清空前的文字回報的游標不會讓舊的數字回來 */
    @Test
    fun edit_數字欄位清空後回報舊的文字_維持空白而且不送出() {
        // Given
        val state = NumberInputState("2500", fractionDigits = 0..0)
        state.focusChanged(true)

        // When
        val staleValue = state.edit(TextFieldValue("2500", TextRange(1)))
        val textAfterStale = state.fieldValue.text
        val sentValue = state.edit(TextFieldValue("1", TextRange(1)))

        // Then
        assertNull(staleValue)
        assertEquals("", textAfterStale)
        assertEquals("1", sentValue)
    }

    /** 驗證旋轉後保留文字、選取範圍與焦點，取回焦點時不移動游標 */
    @Test
    fun restoreFocus_文字欄位旋轉後_保留選取範圍與焦點() {
        // Given
        val state = TextInputState("林書宇")
        state.focusChanged(true)
        state.focusSettled()
        state.edit(TextFieldValue("林書宇", TextRange(1, 2)))
        val restoredState = TextInputState.restore(state.save(isKeyboardVisible = true), value = "", isSecret = false)

        // When
        restoredState.focusChanged(false)
        val isKeyboardVisible = restoredState.restoreFocus { true }

        // Then
        assertEquals(true, isKeyboardVisible)
        assertTrue(restoredState.isFocused)
        assertEquals(TextFieldValue("林書宇", TextRange(1, 2)), restoredState.fieldValue)
    }

    /** 驗證需要保密的內容不寫進保存的畫面狀態，旋轉後改用欄位的值，選取範圍與焦點仍保留 */
    @Test
    fun save_需要保密的內容_不保存文字而且旋轉後保留選取範圍與焦點() {
        // Given
        val state = TextInputState("", isSecret = true)
        state.focusChanged(true)
        state.focusSettled()
        state.edit(TextFieldValue("secret-0001", TextRange(1, 6)))

        // When
        val saved = state.save(isKeyboardVisible = true)
        val restoredState = TextInputState.restore(saved, value = "secret-0001", isSecret = true)
        val isKeyboardVisible = restoredState.restoreFocus { true }

        // Then
        assertEquals(listOf<Any>(true, 1, 6), saved)
        assertEquals(true, isKeyboardVisible)
        assertTrue(restoredState.isFocused)
        assertEquals(TextFieldValue("secret-0001", TextRange(1, 6)), restoredState.fieldValue)
    }

    /** 驗證旋轉後欄位的值變短時，需要保密的欄位把游標移到最後，不超出文字 */
    @Test
    fun restore_需要保密而且值變短_游標在文字的範圍內() {
        // Given
        val state = TextInputState("secret-0001", isSecret = true)
        state.focusChanged(true)

        // When
        val restoredState =
            TextInputState.restore(state.save(isKeyboardVisible = false), value = "secret", isSecret = true)

        // Then
        assertEquals(TextFieldValue("secret", TextRange(6)), restoredState.fieldValue)
    }

    /** 驗證旋轉後不能取回焦點時，數字欄位恢復成沒有輸入的樣子 */
    @Test
    fun restoreFocus_數字欄位旋轉後不能取得焦點_依格式顯示() {
        // Given
        val state = NumberInputState("0", fractionDigits = 2..2)
        state.focusChanged(true)
        state.edit(TextFieldValue("12.", TextRange(3)))
        state.receive("12")
        val restoredState = NumberInputState.restore(state.save(isKeyboardVisible = false), fractionDigits = 2..2)
        val textBeforeFocus = restoredState.fieldValue.text

        // When
        val isKeyboardVisible = restoredState.restoreFocus { false }

        // Then
        assertEquals("12.", textBeforeFocus)
        assertNull(isKeyboardVisible)
        assertFalse(restoredState.isFocused)
        assertEquals("12.00", restoredState.fieldValue.text)
    }
}
