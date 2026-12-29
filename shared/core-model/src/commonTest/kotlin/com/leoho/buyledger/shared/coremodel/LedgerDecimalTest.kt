package com.leoho.buyledger.shared.coremodel

import com.ionspin.kotlin.bignum.decimal.BigDecimal
import com.ionspin.kotlin.bignum.decimal.DecimalMode
import com.ionspin.kotlin.bignum.decimal.RoundingMode
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertNotNull
import kotlin.test.assertNull

/** `LedgerDecimal` 的單元測試；和 Swift 相同的捨入結果由 `decimal-arithmetic` 對照資料驗證 */
class LedgerDecimalTest {

    // spectra-scenario: financial-formula-parity / A quotient is used in a later multiplication
    /** 驗證相除的結果不會讓之後的乘法少掉位數 */
    @Test
    fun ratio_結果再乘大數_保留完整位數() {
        // Given
        val ratio = LedgerDecimal.ratio(decimal("2"), decimal("3"))

        // When
        val product = ratio * decimal("123456789012.3456")

        // Then
        assertEquals("82304526012.34562630041152", CanonicalDecimal.format(product))
    }

    /** 驗證商的有效數字是 50 位，再相加時不減少 */
    @Test
    fun quotient_除不盡_往零截斷到五十位() {
        // Given
        val quotient = LedgerDecimal.quotient(decimal("2"), decimal("3"))

        // When
        val sum = quotient + decimal("100000")

        // Then
        assertEquals("0." + "6".repeat(50), CanonicalDecimal.format(quotient))
        assertEquals("100000." + "6".repeat(50), CanonicalDecimal.format(sum))
    }

    /** 驗證輸入帶著精度設定時，每個函式的回傳值仍不帶 */
    @Test
    fun 所有函式_輸入帶精度設定_回傳值不帶() {
        // Given
        val mode = DecimalMode(decimalPrecision = 5, RoundingMode.ROUND_HALF_AWAY_FROM_ZERO)
        val value = decimal("12.345").copy(decimalMode = mode)

        // When
        val results = listOf(
            LedgerDecimal.ratio(value, decimal("7")),
            LedgerDecimal.quotient(value, decimal("7")),
            LedgerDecimal.fractionFromPercent(value),
            LedgerDecimal.percentFromFraction(value),
            LedgerDecimal.rateFromPercent(value),
            LedgerDecimal.wholePercent(value, decimal("7")),
            LedgerDecimal.roundedUpToTens(value),
            assertNotNull(LedgerDecimal.truncatedToCanonicalDigits(value)),
        ) + FeeRounding.entries.map { LedgerDecimal.rounded(value, it) }

        // Then
        results.forEach { assertNull(it.decimalMode, CanonicalDecimal.format(it)) }
    }

    /** 驗證百分比先捨入到小數兩位再換成費率，負數同樣遠離零 */
    @Test
    fun rateFromPercent_第三位小數是五_遠離零捨入() {
        // Given
        val expected = mapOf(
            "3.665" to "0.0367",
            "-3.665" to "-0.0367",
            "3.6649" to "0.0366",
            "0.004" to "0",
            "99.995" to "1",
            "0" to "0",
        )

        // When
        val actual = expected.mapValues { (percent, _) ->
            CanonicalDecimal.format(LedgerDecimal.rateFromPercent(decimal(percent)))
        }

        // Then
        assertEquals(expected, actual)
    }

    /** 驗證百分比與比例互換時不捨入 */
    @Test
    fun fractionFromPercent_多位小數_互換後不變() {
        // Given
        val percent = decimal("12.34567")

        // When
        val fraction = LedgerDecimal.fractionFromPercent(percent)

        // Then
        assertEquals("0.1234567", CanonicalDecimal.format(fraction))
        assertEquals(percent, LedgerDecimal.percentFromFraction(fraction))
    }

    /** 驗證整數百分比捨去小數，剛好整除時不會少 1 */
    @Test
    fun wholePercent_除不盡與整除_往零捨去() {
        // Given
        val expected = mapOf(
            ("29" to "100") to "29",
            ("1" to "3") to "33",
            ("2" to "3") to "66",
            ("-2" to "3") to "-66",
            ("999.99" to "1000") to "99",
            ("0" to "1000") to "0",
            ("1500" to "1000") to "150",
        )

        // When
        val actual = expected.mapValues { (values, _) ->
            CanonicalDecimal.format(LedgerDecimal.wholePercent(decimal(values.first), decimal(values.second)))
        }

        // Then
        assertEquals(expected, actual)
    }

    /** 驗證金額進位到 10 元，剛好是 10 的倍數時不變 */
    @Test
    fun roundedUpToTens_各種金額_進位到十元() {
        // Given
        val expected =
            mapOf("0" to "0", "0.01" to "10", "10" to "10", "10.0001" to "20", "1428.57" to "1430", "-15" to "-10")

        // When
        val actual = expected.mapValues { (amount, _) ->
            CanonicalDecimal.format(LedgerDecimal.roundedUpToTens(decimal(amount)))
        }

        // Then
        assertEquals(expected, actual)
    }

    /** 驗證取整前先捨入到小數 10 位；商是截斷值時，精確值為整數的費用不會少 1 元 */
    @Test
    fun rounded_截斷的商應為整數_三種取整都得到該整數() {
        // Given
        val truncated = LedgerDecimal.quotient(decimal("200"), decimal("3")) * decimal("0.015")
        val roundings = listOf(FeeRounding.ROUND_UP, FeeRounding.ROUND_HALF_UP, FeeRounding.ROUND_DOWN)

        // When
        val results = roundings.map { CanonicalDecimal.format(LedgerDecimal.rounded(truncated, it)) }

        // Then
        assertEquals(listOf("1", "1", "1"), results)
    }

    /** 驗證不處理尾數時原樣保留，不捨入到小數 10 位 */
    @Test
    fun rounded_不處理尾數_原樣保留() {
        // Given
        val amount = decimal("1.123456789012345")

        // When
        val result = LedgerDecimal.rounded(amount, FeeRounding.UNROUNDED)

        // Then
        assertEquals(amount, result)
    }

    /** 驗證超過 38 位的有效數字往零捨去，正負數都不進位 */
    @Test
    fun truncatedToCanonicalDigits_超過三十八位_往零捨去() {
        // Given
        val expected = mapOf(
            "123456789012345678901234567890.1234567899" to "123456789012345678901234567890.12345678",
            "-123456789012345678901234567890.1234567899" to "-123456789012345678901234567890.12345678",
            "0." + "9".repeat(41) to "0." + "9".repeat(38),
            "9".repeat(38) + ".9" to "9".repeat(38),
        )

        // When
        val actual = expected.mapValues { (text, _) -> truncatedText(text) }

        // Then
        assertEquals(expected, actual)
    }

    /** 驗證位數剛好在上限內的值不變，寫出的字串讀得回 */
    @Test
    fun truncatedToCanonicalDigits_位數在上限內_不變() {
        // Given
        val texts = listOf(
            "0",
            "7.5",
            "-1234.5678",
            "9".repeat(38),
            "1" + "0".repeat(37),
            "0." + "0".repeat(127) + "1",
        )

        // When
        val results = texts.map(::truncatedText)

        // Then
        assertEquals(texts, results)
        results.forEach { assertNotNull(CanonicalDecimal.parse(it), it) }
    }

    /** 驗證小數第 128 位之後的部分往零捨去 */
    @Test
    fun truncatedToCanonicalDigits_小數超過一百二十八位_往零捨去() {
        // Given
        val expected = mapOf(
            "0." + "0".repeat(127) + "19" to "0." + "0".repeat(127) + "1",
            "-0." + "0".repeat(127) + "19" to "-0." + "0".repeat(127) + "1",
            "-0." + "0".repeat(128) + "9" to "0",
        )

        // When
        val actual = expected.mapValues { (text, _) -> truncatedText(text) }

        // Then
        assertEquals(expected, actual)
    }

    /** 驗證整數部分超過 38 位時沒有結果 */
    @Test
    fun truncatedToCanonicalDigits_整數超過三十八位_沒有結果() {
        // Given
        val values = listOf("1" + "0".repeat(38), "-" + "9".repeat(39)).map(::decimal)

        // When
        val results = values.map(LedgerDecimal::truncatedToCanonicalDigits)

        // Then
        results.forEach { assertNull(it) }
    }

    /**
     * 捨去位數後寫成正規化字串
     *
     * @param text 要捨去位數的十進位字串
     * @return 捨去後的正規化字串
     */
    private fun truncatedText(text: String): String =
        CanonicalDecimal.format(assertNotNull(LedgerDecimal.truncatedToCanonicalDigits(decimal(text)), text))

    /**
     * 把十進位字串轉成 `BigDecimal`
     *
     * @param text 十進位數字的字串，例如 `-3.665`
     * @return [text] 轉成的數值
     */
    private fun decimal(text: String): BigDecimal = BigDecimal.parseString(text)
}
