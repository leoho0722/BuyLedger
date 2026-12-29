package com.leoho.buyledger.ui.format

import java.math.BigDecimal
import java.util.Locale

/** 新台幣的代碼 */
private const val TWD = "TWD"

/** 金額前面的正負號 */
enum class AmountSign {

    /** 只有負數顯示 `-` */
    NEGATIVE_ONLY,

    /** 正數與零顯示 `+`，負數顯示 `-` */
    ALWAYS,

    /** 正數顯示 `+`，負數顯示 `-`；捨入後是零時不顯示 */
    EXCEPT_ZERO,
}

/**
 * 顯示新台幣金額，四捨六入五成雙到整數
 *
 * @param amount 共用模組的十進位字串；來源讀不懂時為 `null`
 * @param locale 畫面使用的語言
 * @param sign 正負號的顯示方式
 * @return 例如「$1,234」與「NT$1,234」；不是數字時為「—」
 */
fun formatTwd(
    amount: String?,
    locale: Locale,
    sign: AmountSign = AmountSign.NEGATIVE_ONLY,
): String = amount?.toBigDecimalOrNull()?.let { twdText(it, locale, sign) } ?: UNAVAILABLE_TEXT

/**
 * 顯示共用模組以浮點數提供的新台幣金額，用在走勢圖的說明
 *
 * @param amount 金額
 * @param locale 畫面使用的語言
 * @return 例如「$1,234」與「NT$1,234」；不是數字時為「—」
 */
fun formatTwd(amount: Double, locale: Locale): String =
    amount.toDisplayDecimal()?.let { twdText(it, locale, AmountSign.NEGATIVE_ONLY) } ?: UNAVAILABLE_TEXT

/**
 * 顯示指定幣別的金額，四捨六入五成雙到整數
 *
 * @param amount 共用模組的十進位字串；來源讀不懂時為 `null`
 * @param currencyCode ISO 4217 代碼
 * @param locale 畫面使用的語言
 * @param hasGlyph 字型能不能顯示一個字元，由測試替換
 * @return 例如「¥1,234」，沒有符號或字型無法顯示符號的幣別是「CHF 1,234」；不是數字時為「—」
 */
fun formatCurrency(
    amount: String?,
    currencyCode: String,
    locale: Locale,
    hasGlyph: (Char) -> Boolean = ::systemFontHasGlyph,
): String = amount?.toBigDecimalOrNull()?.let {
    val prefix = currencyPrefix(currencyCode, DisplayLanguage.of(locale), hasGlyph)
    amountText(it, prefix, AmountSign.NEGATIVE_ONLY)
} ?: UNAVAILABLE_TEXT

/**
 * 顯示要扣除的新台幣金額，前面固定加上 `-`，零也不例外
 *
 * @param amount 共用模組的十進位字串；來源讀不懂時為 `null`
 * @param locale 畫面使用的語言
 * @return 例如「-$1,234」；不是數字時為「—」
 */
fun formatDeduction(amount: String?, locale: Locale): String =
    amount?.toBigDecimalOrNull()?.let { "-" + twdText(it, locale, AmountSign.NEGATIVE_ONLY) }
        ?: UNAVAILABLE_TEXT

/**
 * 朗讀一筆訂單的收款與獲利
 *
 * @param revenue 實際收款的十進位字串；來源讀不懂時為 `null`
 * @param profit 獲利的十進位字串；來源讀不懂時為 `null`
 * @param locale 畫面使用的語言
 * @return 以空格連接的兩個金額，例如「$1,000 +$200」；讀不懂的一項是「—」
 */
fun formatRevenueAndProfit(
    revenue: String?,
    profit: String?,
    locale: Locale,
): String = "${formatTwd(revenue, locale)} ${formatTwd(profit, locale, AmountSign.ALWAYS)}"

/**
 * 顯示月目標的進度與目標金額
 *
 * @param percent 已達成的整數百分比
 * @param goal 目標金額的十進位字串；來源讀不懂時為 `null`
 * @param locale 畫面使用的語言
 * @return 例如「50% / $80,000」
 */
fun formatGoalProgress(
    percent: Int,
    goal: String?,
    locale: Locale,
): String = "$percent% / ${formatTwd(goal, locale)}"

/**
 * 組合正負號、新台幣的符號與整數金額
 *
 * @param amount 金額
 * @param locale 畫面使用的語言
 * @param sign 正負號的顯示方式
 * @return 例如「-$1,234」
 */
private fun twdText(
    amount: BigDecimal,
    locale: Locale,
    sign: AmountSign,
): String = amountText(amount, currencyPrefix(TWD, DisplayLanguage.of(locale), hasGlyph = { true }), sign)

/**
 * 組合正負號、金額前面的文字與整數金額
 *
 * @param amount 金額
 * @param prefix 貨幣符號或代碼，包含和數字之間的空格
 * @param sign 正負號的顯示方式
 * @return 例如「-$1,234」
 */
private fun amountText(
    amount: BigDecimal,
    prefix: String,
    sign: AmountSign,
): String {
    val digits = amount.toUnsignedText(fractionDigits = 0..0)
    val signText = when (sign) {
        AmountSign.NEGATIVE_ONLY -> amount.minusSign()
        AmountSign.ALWAYS -> amount.minusSign().ifEmpty { "+" }
        AmountSign.EXCEPT_ZERO -> if (digits == "0") "" else amount.minusSign().ifEmpty { "+" }
    }
    return signText + prefix + digits
}
