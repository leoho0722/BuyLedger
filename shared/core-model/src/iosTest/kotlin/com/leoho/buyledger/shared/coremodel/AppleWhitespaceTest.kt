package com.leoho.buyledger.shared.coremodel

import platform.Foundation.NSCharacterSet
import kotlin.test.Test
import kotlin.test.assertEquals

/** 確認 `trimmedWhitespace` 認定的空白和系統的字元集合相同 */
class AppleWhitespaceTest {

    /** 驗證 UTF-16 的每個字元，兩邊的判斷都相同；系統更新字元集合時這個測試會失敗 */
    @Test
    fun trimmedWhitespace_逐一檢查每個字元_和系統的字元集合相同() {
        // Given
        val characterSet = NSCharacterSet.whitespaceAndNewlineCharacterSet

        // When
        val system = (0x0000..0xFFFF).filter { characterSet.characterIsMember(it.toUShort()) }
        val shared = (0x0000..0xFFFF).filter {
            it
                .toChar()
                .toString()
                .trimmedWhitespace()
                .isEmpty()
        }

        // Then
        assertEquals(system, shared)
    }
}
