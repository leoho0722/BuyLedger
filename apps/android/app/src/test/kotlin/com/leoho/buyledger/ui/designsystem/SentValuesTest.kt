package com.leoho.buyledger.ui.designsystem

import kotlin.test.Test
import kotlin.test.assertEquals

/** 測試欄位分辨讀到的值來自哪裡 */
class SentValuesTest {

    /** 驗證沒有送出過的時候，不同的值是由其他地方改變的 */
    @Test
    fun receive_沒有送出過_不同的值來自其他地方() {
        // Given
        val values = SentValues("甲")

        // When
        val results = listOf("甲", "乙", "乙").map(values::receive)

        // Then
        assertEquals(listOf(ReadBackResult.UNCHANGED, ReadBackResult.EXTERNAL, ReadBackResult.UNCHANGED), results)
        assertEquals("乙", values.lastReadValue)
    }

    /** 驗證連續送出後依序讀回，每一次都認得是自己送出的 */
    @Test
    fun receive_依序讀回連續送出的值_都是自己送出的() {
        // Given
        val values = SentValues("")
        listOf("ㄋ", "ㄋㄧ", "你").forEach(values::send)

        // When
        val results = listOf("", "ㄋ", "ㄋㄧ", "你", "他").map(values::receive)

        // Then
        val expected = listOf(
            ReadBackResult.UNCHANGED,
            ReadBackResult.SENT,
            ReadBackResult.SENT,
            ReadBackResult.SENT,
            ReadBackResult.EXTERNAL,
        )
        assertEquals(expected, results)
    }

    /** 驗證畫面只讀到最後一個值時，較早送出的值也不再等待 */
    @Test
    fun receive_跳過中間的值_不再等待較早的值() {
        // Given
        val values = SentValues("")
        listOf("1", "12").forEach(values::send)

        // When
        val results = listOf("12", "1").map(values::receive)

        // Then
        assertEquals(listOf(ReadBackResult.SENT, ReadBackResult.EXTERNAL), results)
    }

    /** 驗證送出後讀回沒有送出過的值，代表值被調整 */
    @Test
    fun receive_送出後讀回不同的值_是被調整的值() {
        // Given
        val values = SentValues("500")
        values.send("5000")

        // When
        val results = listOf("1000", "500").map(values::receive)

        // Then
        assertEquals(listOf(ReadBackResult.ADJUSTED, ReadBackResult.EXTERNAL), results)
    }

    /** 驗證輸入後又改回原本的值時，不會一直等待中間的值 */
    @Test
    fun receive_改回原本的值_不再等待中間的值() {
        // Given
        val values = SentValues("甲")
        listOf("甲乙", "甲").forEach(values::send)

        // When
        val results = listOf("甲", "甲乙").map(values::receive)

        // Then
        assertEquals(listOf(ReadBackResult.UNCHANGED, ReadBackResult.EXTERNAL), results)
    }

    /** 驗證以傳入的規則比較，寫法不同的相同數字不算改變 */
    @Test
    fun receive_寫法不同但規則認為相同_沒有改變() {
        // Given
        val values = SentValues("5.0") { first, second -> first.toDouble() == second.toDouble() }

        // When
        val result = values.receive("5")

        // Then
        assertEquals(ReadBackResult.UNCHANGED, result)
    }
}
