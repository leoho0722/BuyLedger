package com.leoho.buyledger.ui.designsystem

import kotlin.test.Test
import kotlin.test.assertEquals

/** 測試進度條已完成的比例 */
class BLTintedProgressTest {

    /** 驗證超出範圍或不是數字的進度，都換成可以顯示的比例 */
    @Test
    fun progressFraction_超出範圍與不是數字_換成0到1() {
        // Given
        val expectedFractions = mapOf(
            -0.5f to 0f,
            0f to 0f,
            0.4f to 0.4f,
            1.2f to 1f,
            Float.POSITIVE_INFINITY to 1f,
            Float.NaN to 0f,
        )

        // When
        val fractions = expectedFractions.mapValues { (value, _) -> progressFraction(value) }

        // Then
        assertEquals(expectedFractions, fractions)
    }
}
