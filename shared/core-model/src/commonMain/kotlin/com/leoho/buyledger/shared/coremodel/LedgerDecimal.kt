package com.leoho.buyledger.shared.coremodel

import com.ionspin.kotlin.bignum.decimal.BigDecimal
import com.ionspin.kotlin.bignum.decimal.DecimalMode
import com.ionspin.kotlin.bignum.decimal.RoundingMode
import com.ionspin.kotlin.bignum.integer.BigInteger

/**
 * 公式使用的除法與捨入
 *
 * 加、減、乘直接用運算子，結果是精確值；除法與捨入一律經過這裡，位數和 Swift 的公式相同
 *
 * 回傳值都不帶 `DecimalMode`：帶著它的數值再做加減乘時，結果會被截到同樣的位數
 */
public object LedgerDecimal {

    /** 比例保留的小數位數 */
    private const val RATIO_SCALE = 10L

    /** 百分比保留的小數位數 */
    private const val PERCENT_SCALE = 2L

    /** 商的有效位數，比 Swift 的 `Decimal` (38 到 39 位) 多，之後取整與判斷中點都不受截斷影響 */
    private const val QUOTIENT_DIGITS = 50L

    /** 要交給 Swift 或保存的數值最多的有效位數，和 [CanonicalDecimal.parse] 的上限相同 */
    private const val CANONICAL_DIGITS = 38L

    /** 要交給 Swift 或保存的數值最多的小數位數，和 [CanonicalDecimal.parse] 的上限相同 */
    private const val CANONICAL_FRACTION_DIGITS = 128L

    /** 中點遠離零的捨入方式 */
    private val half = RoundingMode.ROUND_HALF_AWAY_FROM_ZERO

    /**
     * 相除並捨入到小數 10 位，中點遠離零；用於毛利率與成長率
     *
     * 結果還要再捨入到較少位數時改用 [quotient]，否則會進位兩次
     *
     * @param numerator 被除數
     * @param denominator 除數
     * @return 捨入後的商
     * @throws ArithmeticException [denominator] 是 0 時
     */
    public fun ratio(numerator: BigDecimal, denominator: BigDecimal): BigDecimal =
        numerator.divide(denominator, scaleMode(RATIO_SCALE, half)).withoutMode()

    /**
     * 相除並往零的方向截斷到 50 位有效數字；用於之後才捨入的商，例如報價與外幣換算
     *
     * 50 位只是中間值，超過 [CanonicalDecimal.parse] 的上限：交給 Swift 或保存之前要先捨入，
     * 或以 [truncatedToCanonicalDigits] 捨去
     *
     * @param numerator 被除數
     * @param denominator 除數
     * @return 截斷後的商
     * @throws ArithmeticException [denominator] 是 0 時
     */
    public fun quotient(numerator: BigDecimal, denominator: BigDecimal): BigDecimal =
        numerator.divide(denominator, DecimalMode(QUOTIENT_DIGITS, RoundingMode.TOWARDS_ZERO)).withoutMode()

    /**
     * 往零的方向捨去到 [CanonicalDecimal.parse] 讀得回的位數：有效數字 38 位、小數 128 位
     *
     * Swift 的 `Decimal` 相除與相乘超過位數時也是往零截斷，保留 38 到 39 位，所以兩邊的前 38 位相同
     *
     * @param value 要捨去的數值
     * @return 捨去後的數值，不帶 `DecimalMode`；整數部分超過 38 位時沒有讀得回的寫法，回傳 `null`
     */
    public fun truncatedToCanonicalDigits(value: BigDecimal): BigDecimal? {
        if (value.isZero()) return BigDecimal.ZERO
        // `exponent` 是最高位的次方，整數部分有 `exponent + 1` 位
        if (value.exponent >= CANONICAL_DIGITS) return null

        val digitCount = value.significand.numberOfDecimalDigits()
        val fractionDigitCount = digitCount - 1 - value.exponent
        val discardedCount =
            maxOf(digitCount - CANONICAL_DIGITS, fractionDigitCount - CANONICAL_FRACTION_DIGITS, 0L)
        if (discardedCount >= digitCount) return BigDecimal.ZERO

        // 整數除法往零捨去；最高位不變，`exponent` 照舊
        val keptDigits = value.significand / BigInteger.TEN.pow(discardedCount)
        return BigDecimal.fromBigIntegerWithExponent(keptDigits, value.exponent)
    }

    /**
     * 百分比換成比例，不捨入；30 是 0.3
     *
     * @param percent 百分比
     * @return [percent] 除以 100 的比例
     */
    public fun fractionFromPercent(percent: BigDecimal): BigDecimal = percent.moveDecimalPoint(-2).withoutMode()

    /**
     * 比例換成百分比，不捨入；0.3 是 30
     *
     * @param fraction 比例
     * @return [fraction] 乘以 100 的百分比
     */
    public fun percentFromFraction(fraction: BigDecimal): BigDecimal = fraction.moveDecimalPoint(2).withoutMode()

    /**
     * 輸入的百分比換成費率，先捨入到百分比的小數兩位，中點遠離零；3.666 是 0.0367
     *
     * @param percent 輸入的百分比
     * @return 以小數表示的費率
     */
    public fun rateFromPercent(percent: BigDecimal): BigDecimal =
        fractionFromPercent(round(percent, PERCENT_SCALE, half))

    /**
     * 計算部分占整體的整數百分比
     *
     * @param part 部分的數值
     * @param whole 整體的數值
     * @return [part] 占 [whole] 的百分比，小數往零的方向捨去；可以是負數或超過 100
     * @throws ArithmeticException [whole] 是 0 時
     */
    public fun wholePercent(part: BigDecimal, whole: BigDecimal): BigDecimal =
        round(quotient(percentFromFraction(part), whole), scale = 0, RoundingMode.TOWARDS_ZERO)

    /**
     * 依尾數處理方式調整費用金額
     *
     * 取整前先捨入到小數 10 位：外幣換算除不盡時，金額會比精確值略小，直接捨去會少 1 元
     *
     * @param amount 尚未處理尾數的費用金額
     * @param rounding 尾數處理方式
     * @return 處理後的金額；[FeeRounding.UNROUNDED] 時不做任何捨入
     */
    public fun rounded(amount: BigDecimal, rounding: FeeRounding): BigDecimal {
        val direction = when (rounding) {
            FeeRounding.UNROUNDED -> return amount.withoutMode()
            FeeRounding.ROUND_UP -> RoundingMode.CEILING
            FeeRounding.ROUND_HALF_UP -> half
            FeeRounding.ROUND_DOWN -> RoundingMode.FLOOR
        }
        return round(round(amount, RATIO_SCALE, half), scale = 0, direction)
    }

    /**
     * 無條件進位到 10 元；用於報價的建議售價
     *
     * @param amount 要進位的金額
     * @return 不小於 [amount] 的最小 10 的倍數
     */
    public fun roundedUpToTens(amount: BigDecimal): BigDecimal =
        round(amount.moveDecimalPoint(-1), scale = 0, RoundingMode.CEILING).moveDecimalPoint(1)

    /**
     * 捨入到指定的小數位數
     *
     * @param value 要捨入的數值
     * @param scale 保留的小數位數
     * @param roundingMode 捨入方式
     * @return 捨入後的數值，不帶 `DecimalMode`
     */
    private fun round(
        value: BigDecimal,
        scale: Long,
        roundingMode: RoundingMode,
    ): BigDecimal = value.scale(scale, roundingMode).withoutMode()

    /**
     * 以小數位數表示的精度；寫成有效位數時，`7/3` 只會留下 9 位小數
     *
     * @param scale 保留的小數位數
     * @param roundingMode 捨入方式
     * @return 依小數位數捨入的 `DecimalMode`
     */
    private fun scaleMode(scale: Long, roundingMode: RoundingMode) =
        DecimalMode(decimalPrecision = 0, roundingMode = roundingMode, scale = scale)

    /**
     * 去掉數值帶的 `DecimalMode`
     *
     * @return 和接收者相同的數值，不帶 `DecimalMode`
     */
    private fun BigDecimal.withoutMode() = BigDecimal.fromBigIntegerWithExponent(significand, exponent)
}
