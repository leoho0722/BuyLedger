package com.leoho.buyledger.shared.coremodel

import com.ionspin.kotlin.bignum.decimal.BigDecimal
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertNotNull
import kotlin.test.assertNull

/** `CanonicalDecimal` 的單元測試，涵蓋正規化寫法與嚴格讀取 */
class CanonicalDecimalTest {

    // spectra-scenario: kmp-shared-module / Normalising the canonical examples in Kotlin and Swift
    // spectra-scenario: kmp-shared-module / Normalising the canonical examples in Kotlin and Swift / shared normalisation results
    /** 驗證數值寫成正規化字串：去掉尾端的 0，零與負零都是 `0` */
    @Test
    fun format_各種寫法的數值_輸出正規化字串() {
        // Given
        val expectedTexts = mapOf(
            "100.00" to "100",
            "-0.50" to "-0.5",
            "0.000" to "0",
            "-0" to "0",
            "-0.00" to "0",
            "1234567.891" to "1234567.891",
            "0.0001" to "0.0001",
            "999999999999.0001" to "999999999999.0001",
            "007.10" to "7.1",
            "1000000000000000000000" to "1000000000000000000000",
        )

        // When
        val actualTexts = expectedTexts.keys.associateWith { text ->
            CanonicalDecimal.format(assertNotNull(CanonicalDecimal.parse(text), text))
        }

        // Then
        assertEquals(expectedTexts, actualTexts)
    }

    /** 驗證運算得到的數值也寫成正規化字串，不出現指數 */
    @Test
    fun format_運算得到的數值_不使用指數() {
        // Given
        val small = BigDecimal.parseString("1E-10")
        val large = BigDecimal.parseString("1.5E+20")

        // When
        val texts = listOf(small, large, small - small).map(CanonicalDecimal::format)

        // Then
        assertEquals(listOf("0.0000000001", "150000000000000000000", "0"), texts)
    }

    /** 驗證正規化字串讀回後和原本的數值相等 */
    @Test
    fun parse_正規化字串_得到相等的數值() {
        // Given
        val value = BigDecimal.parseString("-12.5")

        // When
        val parsed = CanonicalDecimal.parse(CanonicalDecimal.format(value))

        // Then
        assertEquals(value, parsed)
    }

    /** 驗證整個字串不是十進位數字，或有效數字超過 38 位時沒有結果，不回傳能表示的部分 */
    @Test
    fun parse_不完整的十進位字串_沒有結果() {
        // Given
        val texts = listOf(
            "1,5", "12abc", "-", ".5", "5.", "1e3", " 1", "1 ", "1\n", "+1", "--1", "１", "",
            "123456789012345678901234567890.123456789",
        )

        // When
        val parsed = texts.associateWith(CanonicalDecimal::parse)

        // Then
        parsed.forEach { (text, value) -> assertNull(value, "「$text」應該讀取失敗") }
    }

    /** 驗證有效數字剛好 38 位時可以讀取，開頭的 0 不計入位數 */
    @Test
    fun parse_有效數字三十八位_完整保留() {
        // Given
        val text = "123456789012345678901234567890.12345678"

        // When
        val parsed = assertNotNull(CanonicalDecimal.parse("00$text"))

        // Then
        assertEquals(text, CanonicalDecimal.format(parsed))
    }

    /** 驗證小數位數以 128 位為上限，和 Swift 的 `Decimal` 相同；尾端的 0 不計入位數 */
    @Test
    fun parse_小數位數在上限前後_超過時沒有結果() {
        // Given
        val longest = "0." + "0".repeat(127) + "1"

        // When
        val parsed = listOf(longest, longest + "0", "0.0" + "0".repeat(127) + "1").map(CanonicalDecimal::parse)

        // Then
        assertEquals(listOf(longest, longest, null), parsed.map { it?.let(CanonicalDecimal::format) })
    }
}
