package com.leoho.buyledger.ui.format

import java.math.BigDecimal
import java.math.BigInteger
import java.math.RoundingMode
import kotlin.math.absoluteValue

/** 千分位每一組的位數 */
private const val GROUP_SIZE = 3

/** 浮點數轉換時整數部分的上限，等於 2 的 64 次方 */
private const val SIGNIFICAND_LIMIT = 18_446_744_073_709_551_616.0

/** 每移動一位小數的倍數 */
private const val RADIX = 10

/**
 * 把數值寫成沒有正負號的文字，四捨六入五成雙
 *
 * 不使用系統的數字格式：它的捨入與負零依 Android 版本而異，單元測試的 JVM 也不同
 *
 * @receiver 要顯示的數值，取絕對值
 * @param fractionDigits 最少與最多的小數位數
 * @param isGrouped 是否加上千分位
 * @return 例如「1,234.5」
 */
internal fun BigDecimal.toUnsignedText(fractionDigits: IntRange, isGrouped: Boolean = true): String {
    val rounded = abs().setScale(fractionDigits.last, RoundingMode.HALF_EVEN).toPlainString()
    val integer = rounded.substringBefore('.')
    val fraction = rounded
        .substringAfter('.', missingDelimiterValue = "")
        .trimEnd('0')
        .padEnd(fractionDigits.first, '0')
    val integerText = if (isGrouped) {
        integer
            .reversed()
            .chunked(GROUP_SIZE)
            .joinToString(",")
            .reversed()
    } else {
        integer
    }
    return if (fraction.isEmpty()) integerText else "$integerText.$fraction"
}

/**
 * 數值的負號，捨入後是零的負數也有
 *
 * @receiver 要顯示的數值
 * @return `-`；零與正數是空字串
 */
internal fun BigDecimal.minusSign(): String = if (signum() < 0) "-" else ""

/**
 * 把浮點數轉成十進位，結果和 iOS 的 `Decimal(_: Double)` 相同：在 2 的 64 次方以內取最多位數，其餘捨去
 *
 * 這個轉換會影響剛好一半的捨入，例如 0.235 轉成略小於 0.235 的數值，顯示成 23% 而不是 24%
 *
 * @receiver 共用模組以浮點數提供的比例或圖表數值
 * @return 十進位數值；無限大或不是數字時為 `null`
 */
internal fun Double.toDisplayDecimal(): BigDecimal? {
    if (!isFinite()) return null
    if (this == 0.0) return BigDecimal.ZERO
    var significand = absoluteValue
    var exponent = 0
    while (significand < SIGNIFICAND_LIMIT) {
        significand *= RADIX
        exponent--
    }
    while (significand >= SIGNIFICAND_LIMIT) {
        significand /= RADIX
        exponent++
    }
    val magnitude = BigDecimal(BigInteger(significand.toULong().toString())).scaleByPowerOfTen(exponent)
    return if (this < 0) magnitude.negate() else magnitude
}
