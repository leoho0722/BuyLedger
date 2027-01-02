package com.leoho.buyledger.ui.fx

import kotlin.test.Test
import kotlin.test.assertEquals

/** 測試快捷金額和目前金額的比較 */
class FXQuickAmountsTest {

    /** 驗證數值相等就是同一個金額，小數位數不同也算，讀不懂時不算 */
    @Test
    fun isSameAmount_各種寫法的金額_只比較數值() {
        // Given
        val amounts = listOf("10000", "10000.00", "10000.5", "50000", "", "abc")

        // When
        val matches = amounts.map { isSameAmount("10000", it) }

        // Then
        assertEquals(listOf(true, true, false, false, false, false), matches)
    }
}
