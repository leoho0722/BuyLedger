package com.leoho.buyledger.ui.designsystem

import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertNull

/** 測試數字欄位的編輯規則，案例和 iOS 相同 */
class NumberFieldDraftTest {

    /** 驗證建立時就依格式顯示，不必等到欄位出現 */
    @Test
    fun init_固定兩位小數_依格式顯示() {
        // When
        val draft = NumberFieldDraft("2500", fractionDigits = 2..2)

        // Then
        assertEquals("2500.00", draft.text)
    }

    /** 驗證讀不懂的值顯示「—」 */
    @Test
    fun init_值讀不懂_顯示無法取得() {
        // When
        val draft = NumberFieldDraft("", fractionDigits = 0..0)

        // Then
        assertEquals("—", draft.text)
    }

    /** 驗證取得焦點後清空，接著刪空也不送出 */
    @Test
    fun focus_不同既有金額_清空而且不送出() {
        listOf("0", "2500", "80000").forEach { value ->
            // Given
            val draft = NumberFieldDraft(value, fractionDigits = 0..2)

            // When
            draft.focus()

            // Then
            assertEquals("", draft.text, value)
            assertNull(draft.edit(""), value)
        }
    }

    /** 驗證沒有輸入就離開時還原成原本的樣子，也不送出 */
    @Test
    fun blur_沒有輸入_還原格式而且不送出() {
        mapOf("0" to "0.00", "2500" to "2500.00").forEach { (value, expectedText) ->
            // Given
            val draft = NumberFieldDraft(value, fractionDigits = 2..2)
            draft.focus()

            // When
            draft.blur()

            // Then
            assertEquals(expectedText, draft.text)
            assertNull(draft.edit(draft.text), value)
        }
    }

    /** 驗證已經有焦點時再次通知不會清空輸入中的文字 */
    @Test
    fun focus_已經有焦點_保留輸入中的文字() {
        // Given
        val draft = focusedDraft("2500")
        draft.enter("12.", readBack = "12")

        // When
        draft.focus()

        // Then
        assertEquals("12.", draft.text)
    }

    /** 驗證每次取得焦點都重新清空，刪空時還原成這次取得焦點時的值 */
    @Test
    fun focus_第二次取得焦點_還原的是新的值() {
        // Given
        val draft = focusedDraft("2500")
        draft.enter("1", readBack = "1")
        draft.blur()

        // When
        draft.focus()
        val textAfterFocus = draft.text
        draft.enter("2", readBack = "2")
        val restoredValue = draft.edit("")

        // Then
        assertEquals("", textAfterFocus)
        assertEquals("1", restoredValue)
    }

    /** 驗證上次取得焦點時送出過，不影響這次沒有輸入就刪空 */
    @Test
    fun focus_上次送出過_這次沒有輸入不還原() {
        // Given
        val draft = focusedDraft("2500")
        draft.enter("1", readBack = "1")
        draft.blur()
        draft.focus()
        draft.edit("abc")

        // When
        val restoredValue = draft.edit("")

        // Then
        assertNull(restoredValue)
    }

    // spectra-scenario: text-input-ergonomics / Fraction digits follow the field's format
    // spectra-scenario: text-input-ergonomics / Fraction digits follow the field's format / Parsing outcomes stay the same
    /** 驗證各種輸入送出的值，輸入中保留原文，離開後依讀回的值顯示 */
    @Test
    fun edit_整數小數與讀不懂的文字_送出數值並在離開後套用格式() {
        inputScenarios.forEach { scenario ->
            // Given
            val draft = focusedDraft(scenario.initialValue, scenario.fractionDigits)

            // When
            val sentValue = draft.edit(scenario.input)
            draft.valueChanged(scenario.readBackValue)
            val textWhileFocused = draft.text
            draft.valueChanged(scenario.readBackValue)
            draft.blur()

            // Then
            assertEquals(scenario.sentValue, sentValue, scenario.input)
            assertEquals(scenario.input, textWhileFocused, scenario.input)
            assertEquals(scenario.finalText, draft.text, scenario.input)
        }
    }

    /** 驗證各種寫法都換成正規化的數值，讀不懂的寫法不送出 */
    @Test
    fun edit_逗號與不完整的數字_換成正規化的數值() {
        // Given
        val expectedValues = mapOf(
            "12." to "12",
            ".5" to "0.5",
            "22,8" to "22.8",
            "1,234.5" to "1234.5",
            "1,234" to "1234",
            "-30" to "-30",
            "007" to "7",
            "1000.10" to "1000.1",
            " 5 " to "5",
            "-" to null,
            "." to null,
            "1.2.3" to null,
            "1e5" to null,
            "５０" to null,
        )

        // When
        val sentValues = expectedValues.mapValues { (input, _) -> focusedDraft("0").edit(input) }

        // Then
        assertEquals(expectedValues, sentValues)
    }

    /** 驗證輸入法重複通知相同的文字時不再次送出 */
    @Test
    fun edit_文字沒有改變_不再次送出() {
        // Given
        val draft = focusedDraft("0")
        draft.enter("1000", readBack = "1000")

        // When
        val sentValue = draft.edit("1000")

        // Then
        assertNull(sentValue)
    }

    /** 驗證送出過之後全部刪除會還原，重複通知時只還原一次 */
    @Test
    fun edit_輸入後全部刪除_還原一次取得焦點時的值() {
        // Given
        val draft = focusedDraft("2500")
        draft.enter("1", readBack = "1")

        // When
        val restoredValue = draft.edit("")
        draft.valueChanged("2500")
        val repeatedValue = draft.edit("")

        // Then
        assertEquals("2500", restoredValue)
        assertNull(repeatedValue)
        assertEquals("", draft.text)
    }

    /** 驗證值被調整成上限時，輸入中保留原文，離開後顯示上限 */
    @Test
    fun valueChanged_送出的值被調整_離開後才顯示調整後的值() {
        // Given
        val draft = focusedDraft("500")
        draft.edit("5000")

        // When
        draft.valueChanged("1000")
        val textWhileFocused = draft.text
        draft.blur()

        // Then
        assertEquals("5000", textWhileFocused)
        assertEquals("1000", draft.text)
    }

    /** 驗證連續輸入時較晚讀回較早送出的值，不會蓋掉後面的文字 */
    @Test
    fun valueChanged_較晚讀回較早的值_保留後面輸入的文字() {
        // Given
        val draft = focusedDraft("0")
        draft.edit("1")
        draft.edit("12")

        // When
        draft.valueChanged("1")
        val textAfterFirst = draft.text
        draft.valueChanged("12")

        // Then
        assertEquals("12", textAfterFirst)
        assertEquals("12", draft.text)
    }

    // spectra-scenario: text-input-ergonomics / An outside value change replaces the field text
    /** 驗證不論有沒有焦點，其他地方改變的值都立刻取代文字 */
    @Test
    fun valueChanged_由其他地方改變_依格式取代文字() {
        listOf(true, false).forEach { isFocused ->
            // Given
            val draft = NumberFieldDraft("150000", fractionDigits = 2..2)
            if (isFocused) draft.focus()

            // When
            draft.valueChanged("50000")

            // Then
            assertEquals("50000.00", draft.text, "isFocused = $isFocused")
        }
    }

    /** 驗證其他地方改值之後，沒有輸入過就刪空時不送出 */
    @Test
    fun edit_其他地方改值後刪空_不還原() {
        // Given
        val draft = focusedDraft("150000")
        draft.valueChanged("50000")

        // When
        val restoredValue = draft.edit("")

        // Then
        assertNull(restoredValue)
        assertEquals("", draft.text)
    }

    /** 驗證輸入過之後由其他地方改值，刪空時仍還原成取得焦點時的值 */
    @Test
    fun edit_輸入後由其他地方改值再刪空_還原取得焦點時的值() {
        // Given
        val draft = focusedDraft("150000")
        draft.enter("1", readBack = "1")
        draft.valueChanged("50000")

        // When
        val restoredValue = draft.edit("")

        // Then
        assertEquals("150000", restoredValue)
    }

    /** 驗證小數位數改變時立刻套用，輸入中則等到離開 */
    @Test
    fun fractionDigitsChanged_有沒有焦點_輸入中不改變文字() {
        // Given
        val shownDraft = NumberFieldDraft("5", fractionDigits = 0..0)
        val editedDraft = focusedDraft("0")
        editedDraft.enter("5", readBack = "5")

        // When
        listOf(shownDraft, editedDraft).forEach { it.fractionDigitsChanged(2..2) }
        val textWhileFocused = editedDraft.text
        editedDraft.blur()

        // Then
        assertEquals("5.00", shownDraft.text)
        assertEquals("5", textWhileFocused)
        assertEquals("5.00", editedDraft.text)
    }

    /** 驗證旋轉後還原輸入中的文字，刪空時仍還原成取得焦點時的值 */
    @Test
    fun restore_輸入到一半旋轉_保留文字與還原的值() {
        // Given
        val draft = focusedDraft("2500")
        draft.enter("12.", readBack = "12")

        // When
        val restoredDraft = NumberFieldDraft("12", fractionDigits = 0..0).apply { restore(draft.snapshot()) }
        val restoredText = restoredDraft.text
        val restoredValue = restoredDraft.edit("")

        // Then
        assertEquals("12.", restoredText)
        assertEquals("2500", restoredValue)
    }

    /**
     * 建立已經取得焦點的草稿
     *
     * @param value 取得焦點前的值
     * @param fractionDigits 顯示的小數位數
     * @return 文字是空的草稿
     */
    private fun focusedDraft(value: String, fractionDigits: IntRange = 0..0): NumberFieldDraft =
        NumberFieldDraft(value, fractionDigits).apply { focus() }

    /**
     * 輸入文字，並讀回保存的值
     *
     * @receiver 有焦點的草稿
     * @param text 改完後的整段文字
     * @param readBack 保存後讀回的值
     */
    private fun NumberFieldDraft.enter(text: String, readBack: String) {
        edit(text)
        valueChanged(readBack)
    }

    /**
     * 一種輸入與預期的結果
     *
     * @property initialValue 取得焦點前的值
     * @property input 輸入的文字
     * @property fractionDigits 顯示的小數位數
     * @property sentValue 送出的值；不送出時為 `null`
     * @property readBackValue 保存後讀回的值
     * @property finalText 離開後顯示的文字
     */
    private data class InputScenario(
        val initialValue: String,
        val input: String,
        val fractionDigits: IntRange,
        val sentValue: String?,
        val readBackValue: String,
        val finalText: String,
    )

    /** 測試共用的情境 */
    private companion object {

        /** 整數、小數、讀不懂、沒有輸入與捨入的情境，和 iOS 相同 */
        val inputScenarios = listOf(
            InputScenario("0", "1000", 0..0, sentValue = "1000", readBackValue = "1000", finalText = "1000"),
            InputScenario("0", "22.8", 0..2, sentValue = "22.8", readBackValue = "22.8", finalText = "22.8"),
            InputScenario("80000", "abc", 0..0, sentValue = null, readBackValue = "80000", finalText = "80000"),
            InputScenario("80000", "", 0..0, sentValue = null, readBackValue = "80000", finalText = "80000"),
            InputScenario("0", "", 0..0, sentValue = null, readBackValue = "0", finalText = "0"),
            InputScenario("0", "12.345", 2..2, sentValue = "12.345", readBackValue = "12.35", finalText = "12.35"),
            InputScenario("0", "5", 2..2, sentValue = "5", readBackValue = "5", finalText = "5.00"),
            InputScenario("0", "5", 1..1, sentValue = "5", readBackValue = "5", finalText = "5.0"),
        )
    }
}
