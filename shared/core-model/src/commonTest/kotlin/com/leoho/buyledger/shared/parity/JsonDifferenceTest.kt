package com.leoho.buyledger.shared.parity

import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertNotNull
import kotlin.test.assertNull
import kotlinx.serialization.json.Json

/** 結果比對的單元測試 */
class JsonDifferenceTest {

    // spectra-scenario: financial-formula-parity / A display ratio differs in the last binary digit
    /** 驗證顯示用比例只差最後一個二進位位數時視為相同 */
    @Test
    fun firstDifference_比例只差最後一位_視為相同() {
        assertNull(difference("0.3333333333333333", "0.33333333333333337"))
        assertNull(difference("1", "0.9999999999999999"))
        assertNull(difference("0", "0.0"))
    }

    /** 驗證比例差距超過容許誤差時視為不同 */
    @Test
    fun firstDifference_比例超過容許誤差_視為不同() {
        assertNotNull(difference("0.333333333333", "0.333333333334"))
        assertNotNull(difference("0", "1e-13"))
    }

    /** 驗證整數、字串、布林與缺值都要完全相同 */
    @Test
    fun firstDifference_整數字串布林與缺值_要完全相同() {
        assertNotNull(difference("1000000000000000", "1000000000000001"))
        assertNotNull(difference("\"0.1\"", "\"0.10\""))
        assertNotNull(difference("\"1\"", "1"))
        assertNotNull(difference("true", "false"))
        assertNotNull(difference("null", "0"))
        assertNull(difference("null", "null"))
    }

    /** 驗證少欄位、多欄位與清單長度不同時指出位置 */
    @Test
    fun firstDifference_欄位與長度不同_指出位置() {
        assertEquals("a.c 不在計算結果", difference("{\"a\":{\"b\":1,\"c\":2}}", "{\"a\":{\"b\":1}}"))
        assertEquals("b 不在對照檔", difference("{\"a\":1}", "{\"a\":1,\"b\":2}"))
        assertEquals("a 的對照檔有 2 項，計算結果有 1 項", difference("{\"a\":[1,2]}", "{\"a\":[1]}"))
    }

    /**
     * 解析兩段 JSON 文字，用 [firstDifference] 找出第一個不同之處
     *
     * @param expected 對照檔中的 JSON 文字
     * @param actual 計算結果的 JSON 文字
     * @return 第一個不同之處的說明；相同時是 `null`
     */
    private fun difference(expected: String, actual: String): String? =
        firstDifference(Json.parseToJsonElement(expected), Json.parseToJsonElement(actual))
}
