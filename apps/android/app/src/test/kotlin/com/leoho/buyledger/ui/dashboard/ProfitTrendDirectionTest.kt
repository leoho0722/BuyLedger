package com.leoho.buyledger.ui.dashboard

import kotlin.test.Test
import kotlin.test.assertEquals

/** 測試月獲利走勢朗讀的方向 */
class ProfitTrendDirectionTest {

    /** 驗證只比較頭尾兩個月，中間的起伏不影響；少於兩個月時沒有方向 */
    @Test
    fun profitTrendDirection_各種走勢_只比較頭尾() {
        // Given
        val trends = listOf(
            listOf(100.0, -50.0, 200.0),
            listOf(100.0, 900.0, -1.0),
            listOf(100.0, 900.0, 100.0),
            listOf(100.0),
            emptyList(),
        )

        // When
        val directions = trends.map(::profitTrendDirection)

        // Then
        val expected = listOf(ProfitTrendDirection.UP, ProfitTrendDirection.DOWN, ProfitTrendDirection.FLAT, null, null)
        assertEquals(expected, directions)
    }
}
