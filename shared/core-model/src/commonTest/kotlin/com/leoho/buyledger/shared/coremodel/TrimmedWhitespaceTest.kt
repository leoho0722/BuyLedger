package com.leoho.buyledger.shared.coremodel

import kotlin.test.Test
import kotlin.test.assertEquals

/** `trimmedWhitespace` 的單元測試 */
class TrimmedWhitespaceTest {

    /** 驗證去掉的字元和 Swift 的 `whitespacesAndNewlines` 完全相同，逐一檢查 UTF-16 的每個字元 */
    @Test
    fun trimmedWhitespace_逐一檢查每個字元_只去掉Swift認定的空白() {
        // Given
        val swiftWhitespace = listOf(
            0x0009..0x000D, 0x0020..0x0020, 0x0085..0x0085, 0x00A0..0x00A0, 0x1680..0x1680,
            0x2000..0x200B, 0x2028..0x2029, 0x202F..0x202F, 0x205F..0x205F, 0x3000..0x3000,
        ).flatten()

        // When
        val removed = (0x0000..0xFFFF).filter {
            it
                .toChar()
                .toString()
                .trimmedWhitespace()
                .isEmpty()
        }

        // Then
        assertEquals(swiftWhitespace, removed)
    }

    /** 驗證只去掉頭尾，中間的空白保留 */
    @Test
    fun trimmedWhitespace_頭尾與中間都有空白_只去掉頭尾() {
        assertEquals("a \u3000b", "\t\u3000 a \u3000b\n\u200B".trimmedWhitespace())
    }
}
