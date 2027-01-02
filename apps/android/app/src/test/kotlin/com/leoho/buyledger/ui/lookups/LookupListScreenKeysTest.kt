package com.leoho.buyledger.ui.lookups

import kotlin.test.Test
import kotlin.test.assertEquals

/** 測試主檔清單每一列的識別 */
class LookupListScreenKeysTest {

    /** 驗證重複的名稱各有不同的識別，而且和名稱的順序相同 */
    @Test
    fun occurrenceKeys_有重複的名稱_每一列的識別都不同() {
        // When
        val keys = occurrenceKeys(listOf("信用卡", "無卡", "信用卡", "信用卡"))

        // Then
        assertEquals(listOf("0/信用卡", "0/無卡", "1/信用卡", "2/信用卡"), keys)
    }

    /** 驗證移除其他名稱之後，留下的項目識別不變 */
    @Test
    fun occurrenceKeys_移除其他名稱_留下的識別不變() {
        // Given
        val before = occurrenceKeys(listOf("美妝", "服飾", "精品"))

        // When
        val after = occurrenceKeys(listOf("美妝", "精品"))

        // Then
        assertEquals(before - "0/服飾", after)
    }

    /** 驗證看起來像識別的名稱也不會和其他列相同 */
    @Test
    fun occurrenceKeys_名稱含有斜線與數字_識別仍不重複() {
        // Given
        val names = listOf("0/信用卡", "信用卡", "1/信用卡", "信用卡", "failure", "count", "empty", "guide")

        // When
        val keys = occurrenceKeys(names) + listOf("failure", "count", "empty", "guide")

        // Then
        assertEquals(keys.size, keys.toSet().size)
    }
}
