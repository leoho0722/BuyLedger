package com.leoho.buyledger.shared.coremodel

import kotlin.test.Test
import kotlin.test.assertEquals

/** `composedText` 的單元測試 */
class ComposedTextTest {

    /** 驗證「が」與「é」分開的寫法都合成一個字元 */
    @Test
    fun composedText_字母加上附加符號_合成一個字元() {
        // Given
        val text = "\u304B\u3099e\u0301"

        // When
        val composed = composedText(text)

        // Then
        assertEquals("\u304C\u00E9", composed)
    }

    /** 驗證沒有組合寫法的文字不變，全形也不轉成半形 */
    @Test
    fun composedText_已是組合形式或全形_內容不變() {
        // Given
        val text = "帽子 \uFF21 a"

        // When
        val composed = composedText(text)

        // Then
        assertEquals(text, composed)
    }
}
