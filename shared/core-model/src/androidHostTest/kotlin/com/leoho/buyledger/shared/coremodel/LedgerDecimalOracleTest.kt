package com.leoho.buyledger.shared.coremodel

import com.ionspin.kotlin.bignum.decimal.BigDecimal
import java.math.MathContext
import java.math.RoundingMode
import kotlin.random.Random
import kotlin.test.Test
import kotlin.test.assertEquals

private typealias JavaDecimal = java.math.BigDecimal

/**
 * 以 `java.math.BigDecimal` 檢查 `LedgerDecimal`
 *
 * 十進位套件的除法與捨入曾在進位時算錯位數，升級套件時由這裡發現；隨機數的種子固定，每次執行的案例相同
 */
class LedgerDecimalOracleTest {

    private val random = Random(20_261_223)

    /** 驗證比例、商、費率與整數百分比的捨入 */
    @Test
    fun 除法_大量隨機數_和標準函式庫相同() {
        repeat(CASE_COUNT) {
            // Given
            val numerator = randomDecimal()
            val denominator = generateSequence(::randomDecimal).first { it.signum() != 0 }
            val label = "${numerator.toPlainString()} 與 ${denominator.toPlainString()}"

            // Then
            assertSame(
                numerator.divide(denominator, 10, RoundingMode.HALF_UP),
                LedgerDecimal.ratio(numerator.shared(), denominator.shared()),
                "ratio $label",
            )
            assertSame(
                numerator.divide(denominator, MathContext(50, RoundingMode.DOWN)),
                LedgerDecimal.quotient(numerator.shared(), denominator.shared()),
                "quotient $label",
            )
            assertSame(
                numerator.scaleByPowerOfTen(2).divide(denominator, 0, RoundingMode.DOWN),
                LedgerDecimal.wholePercent(numerator.shared(), denominator.shared()),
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
            assertSame(
                value.setScale(2, RoundingMode.HALF_UP).scaleByPowerOfTen(-2),
                LedgerDecimal.rateFromPercent(value.shared()),
                "rateFromPercent $label",
            )
            directions.forEach { (rounding, direction) ->
                assertSame(
                    value.setScale(10, RoundingMode.HALF_UP).setScale(0, direction),
                    LedgerDecimal.rounded(value.shared(), rounding),
                    "rounded $rounding $label",
                )
            }
            assertSame(
                value.scaleByPowerOfTen(-1).setScale(0, RoundingMode.CEILING).scaleByPowerOfTen(1),
                LedgerDecimal.roundedUpToTens(value.shared()),
                "roundedUpToTens $label",
            )
        }
    }

    /** 產生一個十進位數；一半的數字只由 0、4、5、9 組成，讓中點與連續進位常常出現 */
    private fun randomDecimal(): JavaDecimal {
        val digits = if (random.nextBoolean()) "0459" else "0123456789"
        val text = String(CharArray(random.nextInt(1, 25)) { digits.random(random) })
        val scale = random.nextInt(0, 15)
        val value = JavaDecimal(text.toBigInteger(), scale)
        return if (random.nextInt(4) == 0) value.negate() else value
    }

    private fun JavaDecimal.shared(): BigDecimal = BigDecimal.parseString(toPlainString())

    private fun assertSame(expected: JavaDecimal, actual: BigDecimal, label: String) {
        val expectedText = if (expected.signum() == 0) "0" else expected.stripTrailingZeros().toPlainString()
        assertEquals(expectedText, CanonicalDecimal.format(actual), label)
    }

    private companion object {
        const val CASE_COUNT = 20_000
    }
}
