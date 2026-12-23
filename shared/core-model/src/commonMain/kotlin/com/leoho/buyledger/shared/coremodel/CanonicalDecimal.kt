package com.leoho.buyledger.shared.coremodel

import com.ionspin.kotlin.bignum.decimal.BigDecimal

/**
 * 金額、費率與比例的正規化十進位字串
 *
 * 小數點固定為 `.`，負數前綴 `-`，不用指數與千分位，去掉小數尾端的 0，零與負零都是 `0`；
 * 規則和 `shared/fixtures/parity/` 的對照檔相同
 */
public object CanonicalDecimal {

    /** 完整的十進位字串；只接受 ASCII 數字 */
    private val decimalPattern = Regex("-?[0-9]+(\\.[0-9]+)?")

    /** Swift 的 `Decimal` 能精確表示的有效數字位數，兩個平台採用同一個上限 */
    private const val MAX_SIGNIFICANT_DIGITS = 38

    /** Swift 的 `Decimal` 能表示的小數位數，兩個平台採用同一個上限 */
    private const val MAX_FRACTION_DIGITS = 128

    /** 把 [value] 寫成正規化十進位字串；不檢查位數，超過 [parse] 上限的值寫得出來但讀不回來 */
    public fun format(value: BigDecimal): String = value.toStringExpanded()

    /** 讀取十進位字串；[text] 不是完整的十進位數字，或位數超過 Swift 的 `Decimal` 能表示的範圍時回傳 `null` */
    public fun parse(text: String): BigDecimal? {
        if (!decimalPattern.matches(text)) return null

        val significantDigitCount = text.filter { it in '0'..'9' }.trimStart('0').length
        if (significantDigitCount > MAX_SIGNIFICANT_DIGITS) return null

        val fractionDigitCount = text.substringAfter('.', missingDelimiterValue = "").trimEnd('0').length
        if (fractionDigitCount > MAX_FRACTION_DIGITS) return null

        return BigDecimal.parseString(text)
    }
}
