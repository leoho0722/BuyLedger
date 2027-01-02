package com.leoho.buyledger.shared.coremodel

import com.ionspin.kotlin.bignum.decimal.BigDecimal
import java.math.MathContext
import java.math.RoundingMode
import kotlin.random.Random
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertNotNull
import kotlin.test.assertNull

/** `java.math.BigDecimal` 的別名，用來算出對照的標準答案 */
private typealias JavaDecimal = java.math.BigDecimal

/**
 * 以 `java.math.BigDecimal` 檢查 `LedgerDecimal`
 *
 * 十進位套件的除法與捨入在進位時可能算錯位數，升級套件時用這裡的案例檢查；隨機數的種子固定，每次執行的案例相同
 */
class LedgerDecimalOracleTest {

    /** 產生案例用的隨機數，種子固定 */
    private val random = Random(20_261_223)

    /** 驗證比例、商與整數百分比的捨入 */
    @Test
    fun 除法_大量隨機數_和標準函式庫相同() {
        repeat(CASE_COUNT) {
            // Given
            val numerator = randomDecimal()
            val denominator = generateSequence(::randomDecimal).first { it.signum() != 0 }
            val label = "${numerator.toPlainString()} 與 ${denominator.toPlainString()}"

            // Then
            assertSameValue(
                numerator.divide(denominator, 10, RoundingMode.HALF_UP),
                LedgerDecimal.ratio(numerator.toSharedDecimal(), denominator.toSharedDecimal()),
                "ratio $label",
            )
            assertSameValue(
                numerator.divide(denominator, MathContext(50, RoundingMode.DOWN)),
                LedgerDecimal.quotient(numerator.toSharedDecimal(), denominator.toSharedDecimal()),
                "quotient $label",
            )
            assertSameValue(
                numerator.scaleByPowerOfTen(2).divide(denominator, 0, RoundingMode.DOWN),
                LedgerDecimal.wholePercent(numerator.toSharedDecimal(), denominator.toSharedDecimal()),
                "wholePercent $label",
            )
        }
    }

    /** 驗證費率、三種取整與進位到 10 元 */
    @Test
    fun 捨入_大量隨機數_和標準函式庫相同() {
        val directions = mapOf(
            FeeRounding.ROUND_UP to RoundingMode.CEILING,
            FeeRounding.ROUND_HALF_UP to RoundingMode.HALF_UP,
            FeeRounding.ROUND_DOWN to RoundingMode.FLOOR,
        )
        repeat(CASE_COUNT) {
            // Given
            val value = randomDecimal()
            val label = value.toPlainString()

            // Then
            assertSameValue(
                value.setScale(2, RoundingMode.HALF_UP).scaleByPowerOfTen(-2),
                LedgerDecimal.rateFromPercent(value.toSharedDecimal()),
                "rateFromPercent $label",
            )
            directions.forEach { (rounding, direction) ->
                assertSameValue(
                    value.setScale(10, RoundingMode.HALF_UP).setScale(0, direction),
                    LedgerDecimal.rounded(value.toSharedDecimal(), rounding),
                    "rounded $rounding $label",
                )
            }
            assertSameValue(
                value.scaleByPowerOfTen(-1).setScale(0, RoundingMode.CEILING).scaleByPowerOfTen(1),
                LedgerDecimal.roundedUpToTens(value.toSharedDecimal()),
                "roundedUpToTens $label",
            )
        }
    }

    /** 驗證往零捨去到 38 位有效數字與 128 位小數，整數部分超過 38 位時沒有結果 */
    @Test
    fun 捨去位數_大量隨機數_和標準函式庫相同() {
        repeat(CASE_COUNT) {
            // Given
            val value = randomDecimalWithin(digitLimit = 90, scaleLimit = 150)
            val label = value.toPlainString()

            // When
            val actual = LedgerDecimal.truncatedToCanonicalDigits(value.toSharedDecimal())

            // Then
            if (value.precision() - value.scale() > 38) {
                assertNull(actual, label)
            } else {
                val rounded = value.round(MathContext(38, RoundingMode.DOWN))
                val expected = if (rounded.scale() > 128) rounded.setScale(128, RoundingMode.DOWN) else rounded
                assertSameValue(expected, assertNotNull(actual, label), "truncatedToCanonicalDigits $label")
            }
        }
    }

    /**
     * 產生一個十進位數；一半的數字只由 0、4、5、9 組成，讓中點與連續進位常常出現
     *
     * @param digitLimit 數字個數的上限，不含
     * @param scaleLimit 小數位數的上限，不含
     * @return 隨機產生的十進位數，約四分之一是負數
     */
    private fun randomDecimalWithin(digitLimit: Int, scaleLimit: Int): JavaDecimal {
        val digits = if (random.nextBoolean()) "0459" else "0123456789"
        val text = String(CharArray(random.nextInt(1, digitLimit)) { digits.random(random) })
        val scale = random.nextInt(0, scaleLimit)
        val value = JavaDecimal(text.toBigInteger(), scale)
        return if (random.nextInt(4) == 0) value.negate() else value
    }

    /**
     * 產生除法與捨入案例用的十進位數，位數在公式實際使用的範圍
     *
     * @return 最多 24 個數字、14 位小數的十進位數
     */
    private fun randomDecimal(): JavaDecimal = randomDecimalWithin(digitLimit = 25, scaleLimit = 15)

    /**
     * 把這個 [JavaDecimal] 轉成 `LedgerDecimal` 使用的 `BigDecimal`
     *
     * @return 數值相同的 `BigDecimal`
     */
    private fun JavaDecimal.toSharedDecimal(): BigDecimal = BigDecimal.parseString(toPlainString())

    /**
     * 比對 [actual] 與 [expected] 的數值，不同時以 [label] 作為失敗訊息
     *
     * @param expected `java.math.BigDecimal` 算出的結果
     * @param actual `LedgerDecimal` 算出的結果
     * @param label 失敗時顯示的說明，含函式名稱與輸入的數字
     */
    private fun assertSameValue(
        expected: JavaDecimal,
        actual: BigDecimal,
        label: String,
    ) {
        val expectedText = if (expected.signum() == 0) "0" else expected.stripTrailingZeros().toPlainString()
        assertEquals(expectedText, CanonicalDecimal.format(actual), label)
    }

    /** 測試共用的常數 */
    private companion object {
        /** 每個測試產生的隨機案例數 */
        const val CASE_COUNT = 20_000
    }
}
