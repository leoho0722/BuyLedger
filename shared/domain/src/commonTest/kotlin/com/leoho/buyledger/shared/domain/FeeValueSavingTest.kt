package com.leoho.buyledger.shared.domain

import com.leoho.buyledger.shared.coremodel.FeeCalculation
import kotlin.test.Test
import kotlin.test.assertEquals

/** 主檔表單儲存時的費用數值：費率捨入到百分比兩位，沒改動的既有費率維持原值 */
class FeeValueSavingTest {

    /** 驗證比例以百分比顯示，固定金額原樣 */
    @Test
    fun editorValue_比例與固定金額_比例換成百分比() {
        // Given
        val stored = decimal("0.03666")

        // When
        val values = listOf(FeeCalculation.RATE, FeeCalculation.FIXED_AMOUNT).map { it.editorValue(stored) }

        // Then
        assertEquals(listOf(decimal("3.666"), stored), values)
    }

    // spectra-scenario: lookup-management / A rate with three percentage decimals
    /** 驗證新輸入的百分比捨入到兩位小數再換成小數 */
    @Test
    fun savedValue_沒有原值的比例_捨入到百分比兩位() {
        // Given
        val inputs = listOf("3.666", "3.665", "3.664", "5", "0")

        // When
        val saved = inputs.map { FeeCalculation.RATE.savedValue(decimal(it), openedValue = null) }

        // Then
        assertEquals(listOf("0.0367", "0.0367", "0.0366", "0.05", "0").map(::decimal), saved)
    }

    // spectra-scenario: lookup-management / A rate stored earlier is not rewritten
    /** 驗證輸入值仍是開啟時顯示的百分比時沿用原值，改動後才捨入 */
    @Test
    fun savedValue_既有比例超過兩位小數_沒改動時維持原值() {
        // Given
        val opened = decimal("0.03666")
        val inputs = listOf("3.666", "3.6660", "3.67", "3.665")

        // When
        val saved = inputs.map { FeeCalculation.RATE.savedValue(decimal(it), openedValue = opened) }

        // Then
        assertEquals(listOf("0.03666", "0.03666", "0.0367", "0.0367").map(::decimal), saved)
    }

    // spectra-scenario: lookup-management / A rate that rounds into the allowed range
    /** 驗證捨入後剛好百分之百的輸入在允許範圍內 */
    @Test
    fun savedValue_捨入後剛好百分之百_在允許範圍內() {
        // Given
        val input = decimal("100.004")

        // When
        val saved = FeeCalculation.RATE.savedValue(input, openedValue = null)

        // Then
        assertEquals(decimal("1"), saved)
        assertEquals(true, FeeCalculation.RATE.isValid(saved))
    }

    // spectra-scenario: lookup-management / A fixed amount keeps its decimals
    /** 驗證固定金額不捨入，原本的比例值也不影響 */
    @Test
    fun savedValue_固定金額超過兩位小數_維持輸入值() {
        // Given
        val input = decimal("30.555")

        // When
        val saved = listOf(null, decimal("0.30555")).map { FeeCalculation.FIXED_AMOUNT.savedValue(input, it) }

        // Then
        assertEquals(listOf(input, input), saved)
    }
}
