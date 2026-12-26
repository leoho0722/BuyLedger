package com.leoho.buyledger.shared.capabilities

import com.ionspin.kotlin.bignum.integer.BigInteger
import com.ionspin.kotlin.bignum.integer.toBigInteger
import kotlin.math.abs

/**
 * 依 Swift `Decimal` 的算法在浮點數與十進位字串之間轉換
 *
 * iOS 以浮點數保存月目標，兩個方向都不是最接近的值；算法不同時，同一個保存值在兩個平台會讀出不同的金額
 */
internal object SwiftDecimalConversion {

    /** 浮點數轉換時尾數的上限，2 的 64 次方 */
    private const val MANTISSA_LIMIT: Double = 18446744073709551616.0

    /** 十進位的基數 */
    private const val DECIMAL_BASE: Double = 10.0

    /** Swift 把尾數分段保存，每一段的位元數 */
    private const val CHUNK_BITS: Int = 16

    /** 每一段的大小，2 的 16 次方 */
    private const val CHUNK_SIZE: Double = 65536.0

    /**
     * 和 Swift `Decimal(_: Double)` 相同的十進位字串
     *
     * 把絕對值乘或除以十，直到是小於 [MANTISSA_LIMIT] 的最大值，再取整數部分當尾數
     *
     * @param value 有限的浮點數
     * @return 沒有多餘的零的十進位字串
     */
    fun decimalText(value: Double): String {
        if (value == 0.0) return "0"

        var magnitude = abs(value)
        var exponent = 0
        while (magnitude < MANTISSA_LIMIT) {
            magnitude *= DECIMAL_BASE
            exponent--
        }
        while (magnitude >= MANTISSA_LIMIT) {
            magnitude /= DECIMAL_BASE
            exponent++
        }

        val digits = magnitude.toULong().toString()
        val unsigned = if (exponent >= 0) {
            digits + "0".repeat(exponent)
        } else {
            val padded = digits.padStart(1 - exponent, '0')
            "${padded.dropLast(-exponent)}.${padded.takeLast(-exponent)}".trimEnd('0').trimEnd('.')
        }
        return if (value < 0) "-$unsigned" else unsigned
    }

    /**
     * 和 Swift `NSDecimalNumber.doubleValue` 相同的浮點數
     *
     * 尾數由高到低逐段累加成浮點數，再一次一次除以十
     *
     * @param text 正規化十進位字串
     * @return 對應的浮點數
     */
    fun doubleValue(text: String): Double {
        val unsigned = text.removePrefix("-")
        val fractionLength = unsigned.substringAfter('.', missingDelimiterValue = "").length
        val mantissa = BigInteger.parseString(unsigned.replace(".", ""))

        var magnitude = chunks(mantissa).fold(0.0) { sum, chunk -> sum * CHUNK_SIZE + chunk }
        repeat(fractionLength) { magnitude /= DECIMAL_BASE }
        return if (text.startsWith("-")) -magnitude else magnitude
    }

    /**
     * 尾數的各段，由高到低
     *
     * @param mantissa 不是負數的尾數
     * @return 每一段的值；零沒有任何一段
     */
    private fun chunks(mantissa: BigInteger): List<Double> {
        val size = (1 shl CHUNK_BITS).toBigInteger()
        val lowToHigh = mutableListOf<Double>()
        var rest = mantissa
        while (!rest.isZero()) {
            val (quotient, remainder) = rest.divideAndRemainder(size)
            lowToHigh += remainder.intValue().toDouble()
            rest = quotient
        }
        return lowToHigh.reversed()
    }
}
