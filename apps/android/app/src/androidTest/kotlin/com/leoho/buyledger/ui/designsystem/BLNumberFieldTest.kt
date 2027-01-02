package com.leoho.buyledger.ui.designsystem

import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.test.assertHeightIsAtLeast
import androidx.compose.ui.test.click
import androidx.compose.ui.test.hasContentDescription
import androidx.compose.ui.test.junit4.v2.createEmptyComposeRule
import androidx.compose.ui.test.performTouchInput
import androidx.compose.ui.unit.dp
import com.leoho.buyledger.testing.ScreenDriver
import io.github.leoho0722.leokit.LKTheme
import org.junit.Rule
import java.math.RoundingMode
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertTrue

/** 測試數字欄位取得焦點時清空、離開時還原或套用格式，以及收起鍵盤 */
class BLNumberFieldTest {

    /** 讀取畫面內容的規則 */
    @get:Rule(order = 0)
    val composeRule = createEmptyComposeRule()

    /** 顯示欄位的畫面 */
    @get:Rule(order = 1)
    val component = ComponentRule(composeRule)

    /** 商品名稱，同一個畫面裡的文字欄位 */
    private var name by mutableStateOf("毛巾")

    /** 整數的金額 */
    private val charge = NumberInput("收款金額", "0", fractionDigits = 0..0)

    /** 最多兩位小數的金額 */
    private val principal = NumberInput("本金", "2500", fractionDigits = 0..2)

    /** 固定兩位小數的比例 */
    private val rate = NumberInput("手續費", "0", fractionDigits = 2..2)

    // spectra-scenario: text-input-ergonomics / Typing replaces a displayed zero
    // spectra-scenario: text-input-ergonomics / Typing replaces a displayed zero / Zero fields
    // spectra-scenario: text-input-ergonomics / Typing replaces an existing value
    /** 驗證逐鍵輸入會取代原本的值，輸入中是原文，離開後依欄位的格式顯示 */
    @Test
    fun type_聚焦後輸入_取代原值而且失焦後保留() {
        // Given
        val screen = showFields()
        val examples = listOf(
            Example(charge, typedText = "1000", finalText = "1000", value = "1000"),
            Example(principal, typedText = "1000", finalText = "1000", value = "1000"),
            Example(rate, typedText = "5", finalText = "5.00", value = "5"),
        )

        examples.forEach { example ->
            val label = example.input.label

            // When
            screen.tapFieldStart(label)
            example.typedText.forEach { screen.type(label, it.toString()) }
            val textWhileFocused = screen.fieldText(label)
            val valueWhileFocused = example.input.value
            screen.pressImeAction(label)

            // Then
            assertEquals(example.typedText, textWhileFocused, label)
            assertEquals(example.value, valueWhileFocused, label)
            assertEquals(example.finalText, screen.fieldText(label), label)
            assertEquals(example.value, example.input.value, label)
        }
    }

    // spectra-scenario: text-input-ergonomics / An untouched field returns to its display
    // spectra-scenario: text-input-ergonomics / An untouched field returns to its display / Untouched fields
    /** 驗證取得焦點時清空，沒有輸入就離開時顯示原本的文字，也不改變值 */
    @Test
    fun focus_沒有輸入就失焦_先清空再還原原值() {
        // Given
        val screen = showFields()

        mapOf(rate to "0.00", principal to "2500", charge to "0").forEach { (input, originalText) ->
            assertEquals(originalText, screen.fieldText(input.label))

            // When
            screen.tapFieldStart(input.label)
            val textWhileFocused = screen.fieldText(input.label)
            screen.pressImeAction(input.label)

            // Then
            assertEquals("", textWhileFocused, input.label)
            assertEquals(originalText, screen.fieldText(input.label))
            assertEquals(emptyList(), input.sentValues, input.label)
        }
    }

    // spectra-scenario: text-input-ergonomics / A later tap does not clear typed text
    /** 驗證輸入之後再點同一個欄位，不會再次清空 */
    @Test
    fun tap_已經輸入後再點一次_保留輸入的文字() {
        // Given
        val screen = showFields()
        screen.tapFieldStart(rate.label)
        screen.type(rate.label, "12")

        // When
        // 間隔夠久才不會算成點兩下
        composeRule.mainClock.advanceTimeBy(TAP_INTERVAL_MILLIS)
        screen.tapFieldStart(rate.label)
        screen.type(rate.label, "3")

        // Then
        val editedText = screen.fieldText(rate.label)
        assertEquals("12", editedText.replace("3", ""))
        assertEquals(3, editedText.length)
    }

    // spectra-scenario: text-input-ergonomics / Moving focus between quote fields also clears
    // spectra-scenario: text-input-ergonomics / Moving focus from another field also clears
    /** 驗證不收鍵盤直接換到另一個欄位時，新的欄位清空，沒有輸入的欄位還原 */
    @Test
    fun focus_由另一個數字欄位直接移過來_輸入取代原值() {
        // Given
        charge.value = "30"
        val screen = showFields()
        screen.tapFieldStart(principal.label)

        // When
        screen.tapFieldStart(charge.label)
        screen.type(charge.label, "5")

        // Then
        assertEquals("5", screen.fieldText(charge.label))
        assertEquals("2500", screen.fieldText(principal.label))
        assertEquals("2500", principal.value)

        // When
        screen.tapFieldStart(NAME_LABEL)
        screen.tapFieldStart(charge.label)
        screen.type(charge.label, "95")

        // Then
        assertEquals("95", screen.fieldText(charge.label))
        assertEquals("毛巾", name)
    }

    /** 驗證輸入到小數點時不會被讀回的整數取代，接著輸入的數字在小數點後面 */
    @Test
    fun type_輸入到小數點_保留小數點而且可以接著輸入() {
        // Given
        val screen = showFields()
        screen.tapFieldStart(principal.label)

        // When
        "12.".forEach { screen.type(principal.label, it.toString()) }
        val textAfterPoint = screen.fieldText(principal.label)
        screen.type(principal.label, "5")

        // Then
        assertEquals("12.", textAfterPoint)
        assertEquals("12.5", screen.fieldText(principal.label))
        assertEquals("12.5", principal.value)
    }

    /** 驗證輸入超過小數位數時保留原文，離開後顯示呼叫端捨入的值 */
    @Test
    fun blur_輸入三位小數_依欄位的小數位數捨入() {
        // Given
        val screen = showFields()
        screen.tapFieldStart(rate.label)

        // When
        screen.type(rate.label, "12.345")
        val textWhileFocused = screen.fieldText(rate.label)
        screen.pressImeAction(rate.label)

        // Then
        assertEquals("12.345", textWhileFocused)
        assertEquals("12.35", screen.fieldText(rate.label))
        assertEquals("12.35", rate.value)
    }

    /** 驗證沒有固定小數位數的金額，離開後保留輸入的小數 */
    @Test
    fun blur_輸入小數_失焦後保留小數() {
        // Given
        val screen = showFields()
        screen.tapFieldStart(principal.label)

        // When
        screen.type(principal.label, "1234.5")
        screen.pressImeAction(principal.label)

        // Then
        assertEquals("1234.5", screen.fieldText(principal.label))
        assertEquals("1234.5", principal.value)
    }

    // spectra-scenario: text-input-ergonomics / Done button dismisses the keyboard
    // spectra-scenario: keyboard-dismissal-paths / Numeric keyboard dismisses through the toolbar
    // spectra-scenario: keyboard-dismissal-paths / Focus is cleared through a named dismissal path
    /** 驗證按下「完成」後清除焦點並收起鍵盤，輸入的值保留 */
    @Test
    fun imeAction_按完成_收起鍵盤並保留輸入() {
        // Given
        val screen = showFields()
        screen.type(charge.label, "1000")
        assertTrue(screen.isFocused(charge.label))

        // When
        screen.finishTyping(charge.label)

        // Then
        assertFalse(screen.isFocused(charge.label))
        assertEquals("1000", charge.value)
    }

    /** 驗證輸入後全部刪除時送出取得焦點時的值，離開後也顯示它 */
    @Test
    fun type_輸入後全部刪除_還原取得焦點時的值() {
        // Given
        val screen = showFields()
        screen.type(principal.label, "1")

        // When
        screen.replaceText(principal.label, "")
        val valueWhileFocused = principal.value
        screen.pressImeAction(principal.label)

        // Then
        assertEquals("2500", valueWhileFocused)
        assertEquals("2500", screen.fieldText(principal.label))
    }

    /** 驗證輸入到小數點時旋轉，原文與焦點都保留，可以接著輸入 */
    @Test
    fun rotate_輸入到小數點時旋轉_保留原文與焦點() {
        // Given
        val screen = showFields()
        screen.type(principal.label, "12.")

        // When
        screen.rotate()

        // Then
        assertTrue(screen.isFocused(principal.label))
        assertEquals("12.", screen.fieldText(principal.label))
        screen.type(principal.label, "5")
        assertEquals("12.5", principal.value)
    }

    // spectra-scenario: text-input-ergonomics / Tapping the row edge focuses the field
    /** 驗證欄位至少 48dp 高，點選上緣也會取得焦點 */
    @Test
    fun tap_點欄位的上緣_取得焦點() {
        // Given
        val screen = showFields()
        val field = composeRule.onNode(hasContentDescription(charge.label))
        field.assertHeightIsAtLeast(48.dp)

        // When
        field.performTouchInput { click(Offset(centerX, 2.dp.toPx())) }

        // Then
        assertTrue(screen.isFocused(charge.label))
    }

    /**
     * 顯示一個文字欄位與三個數字欄位，輸入的值依欄位的小數位數捨入後讀回
     *
     * @return 操作畫面的物件
     */
    private fun showFields(): ScreenDriver = component.show {
        Column(Modifier.verticalScroll(rememberScrollState())) {
            BLTextField(name, onValueChange = { name = it }, label = NAME_LABEL)
            listOf(charge, principal, rate).forEach { input ->
                BLNumberField(
                    value = input.value,
                    onValueChange = input::send,
                    label = input.label,
                    modifier = Modifier.fillMaxWidth(),
                    fractionDigits = input.fractionDigits,
                    textStyle = LKTheme.typography.body,
                )
            }
        }
    }

    /**
     * 一個數字欄位與它的值
     *
     * @property label 朗讀的名稱
     * @param initialValue 一開始的值
     * @property fractionDigits 顯示的小數位數
     */
    private class NumberInput(
        val label: String,
        initialValue: String,
        val fractionDigits: IntRange,
    ) {

        /** 目前的值 */
        var value by mutableStateOf(initialValue)

        /** 依序記下欄位送出的值 */
        val sentValues = mutableListOf<String>()

        /**
         * 收到輸入的值，超過小數位數時四捨五入
         *
         * @param value 正規化的十進位字串
         */
        fun send(value: String) {
            sentValues += value
            val number = value.toBigDecimal()
            val scale = minOf(number.scale(), fractionDigits.last).coerceAtLeast(0)
            this.value = number.setScale(scale, RoundingMode.HALF_UP).toPlainString()
        }
    }

    /**
     * 在一個欄位輸入的例子
     *
     * @property input 欄位
     * @property typedText 逐鍵輸入的文字
     * @property finalText 離開後顯示的文字
     * @property value 送出的值
     */
    private class Example(
        val input: NumberInput,
        val typedText: String,
        val finalText: String,
        val value: String,
    )

    /** 測試共用的內容 */
    private companion object {

        /** 文字欄位的名稱 */
        const val NAME_LABEL = "商品名稱"

        /** 兩次點選的間隔 */
        const val TAP_INTERVAL_MILLIS = 1_000L
    }
}
