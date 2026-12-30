package com.leoho.buyledger.ui.format

import java.math.BigDecimal
import java.math.RoundingMode

/** 沒有指定小數位數時採用的範圍，和 iOS 數字格式的預設相同 */
private val defaultFractionDigits = 0..6

/** 匯率固定顯示的小數位數 */
private val rateFractionDigits = 4..4

/** 百分比、趨勢與百分點固定顯示的小數位數 */
private val changeFractionDigits = 1..1

/** 訂單費用的百分比最多顯示的小數位數，和儲存時保留的位數相同 */
private const val FEE_FRACTION_DIGITS = 2

/** 比值換成百分比時移動的位數 */
private const val PERCENT_SCALE = 2

/** 和上個月比較時的顯示方式 */
enum class MonthOverMonthStyle {

    /** 方向箭頭與變化幅度，例如「↑ 12.3% MoM」 */
    ARROW_PERCENT,

    /** 帶正負號的百分比，例如「+12.3% MoM」 */
    SIGNED_PERCENT,

    /** 帶正負號的百分點，例如「+1.2 pt MoM」 */
    SIGNED_POINTS,
}

/**
 * 顯示數字，四捨六入五成雙；兩種語言的結果相同
 *
 * @param value 共用模組的十進位字串；來源讀不懂時為 `null`
 * @param fractionDigits 最少與最多的小數位數
 * @param isGrouped 是否加上千分位；輸入欄的內容不加
 * @return 例如「1,234.5」；不是數字時為「—」
 */
fun formatNumber(
    value: String?,
    fractionDigits: IntRange = defaultFractionDigits,
    isGrouped: Boolean = true,
): String = value?.toBigDecimalOrNull()?.let { it.minusSign() + it.toUnsignedText(fractionDigits, isGrouped) }
    ?: UNAVAILABLE_TEXT

/**
 * 顯示匯率，固定四位小數；兩種語言的結果相同
 *
 * @param rate 一單位外幣等於多少新台幣，共用模組的十進位字串；沒有匯率時為 `null`
 * @return 例如「0.0233」；不是數字時為「—」
 */
fun formatRate(rate: String?): String = formatNumber(rate, rateFractionDigits)

/**
 * 顯示筆數，加上千分位；兩種語言的結果相同
 *
 * 字串資源裡的筆數也先轉成這段文字，再以 `%1$s` 帶入；`%1$d` 不會加上千分位
 *
 * @param count 筆數；來源讀不懂時為 `null`
 * @return 例如「1,234」；沒有筆數時為「—」
 */
fun formatCount(count: Int?): String = formatNumber(count?.toString(), fractionDigits = 0..0)

/**
 * 顯示已完成與全部的筆數，不加千分位；兩種語言的結果相同
 *
 * @param done 已完成的筆數
 * @param total 全部的筆數
 * @return 例如「2/5」
 */
fun formatProgress(done: Int, total: Int): String = "$done/$total"

/**
 * 顯示比值的百分比，四捨六入五成雙；兩種語言的結果相同
 *
 * @param ratio 比值的十進位字串，例如 `0.123`；來源讀不懂時為 `null`
 * @param fractionDigits 最少與最多的小數位數
 * @return 例如「12.3%」；不是數字時為「—」
 */
fun formatPercent(ratio: String?, fractionDigits: IntRange): String =
    ratio?.toBigDecimalOrNull()?.let { percentText(it, fractionDigits) } ?: UNAVAILABLE_TEXT

/**
 * 顯示共用模組以浮點數提供的比值；兩種語言的結果相同
 *
 * @param ratio 比值，例如 `0.123`
 * @param fractionDigits 最少與最多的小數位數
 * @return 例如「12%」；不是數字時為「—」
 */
fun formatPercent(ratio: Double, fractionDigits: IntRange): String =
    ratio.toDisplayDecimal()?.let { percentText(it, fractionDigits) } ?: UNAVAILABLE_TEXT

/**
 * 顯示已經是百分數的數值，例如報價的預估毛利率，四捨六入五成雙；兩種語言的結果相同
 *
 * @param percent 百分數的十進位字串，例如 `30.38` 是 30.38%；來源讀不懂時為 `null`
 * @param fractionDigits 最少與最多的小數位數
 * @return 例如「30.4%」；不是數字時為「—」
 */
fun formatPercentValue(percent: String?, fractionDigits: IntRange): String =
    percent?.toBigDecimalOrNull()?.let { percentValueText(it, fractionDigits) } ?: UNAVAILABLE_TEXT

/**
 * 顯示訂單費用的百分比，最多兩位小數；兩種語言的結果相同
 *
 * 捨入和儲存費率時相同，剛好一半時遠離零，所以不能改用 [formatPercentValue]
 *
 * @param percent 百分數的十進位字串，例如 `2.25` 是 2.25%；來源讀不懂時為 `null`
 * @return 例如「2.25%」；不是數字時為「—」
 */
fun formatFeePercent(percent: String?): String {
    val rounded = percent?.toBigDecimalOrNull()?.setScale(FEE_FRACTION_DIGITS, RoundingMode.HALF_UP)
    return rounded?.let { percentValueText(it, 0..FEE_FRACTION_DIGITS) } ?: UNAVAILABLE_TEXT
}

/**
 * 以箭頭顯示變化的方向與幅度，零是向上；兩種語言的結果相同
 *
 * @param change 變化比值的十進位字串；來源讀不懂時為 `null`
 * @return 例如「↓ 12.3%」；不是數字時為「—」
 */
fun formatTrendPercent(change: String?): String = change?.toBigDecimalOrNull()?.let(::trendText) ?: UNAVAILABLE_TEXT

/**
 * 顯示和上個月比較的變化；兩種語言的結果相同
 *
 * @param change 變化比值的十進位字串；上個月沒有資料或讀不懂時為 `null`
 * @param style 顯示方式
 * @return 例如「↑ 12.3% MoM」；沒有比值時為「— MoM」
 */
fun formatMonthOverMonth(change: String?, style: MonthOverMonthStyle): String {
    val text = change?.toBigDecimalOrNull()?.let { value ->
        val plusSign = if (value.signum() < 0) "" else "+"
        when (style) {
            MonthOverMonthStyle.ARROW_PERCENT -> trendText(value)

            MonthOverMonthStyle.SIGNED_PERCENT -> plusSign + percentText(value, changeFractionDigits)

            MonthOverMonthStyle.SIGNED_POINTS -> {
                val points = value.movePointRight(PERCENT_SCALE)
                plusSign + points.minusSign() + points.toUnsignedText(changeFractionDigits) + " pt"
            }
        }
    }
    return "${text ?: UNAVAILABLE_TEXT} MoM"
}

/**
 * 把比值寫成百分比
 *
 * @param ratio 比值
 * @param fractionDigits 最少與最多的小數位數
 * @return 例如「-12.3%」
 */
private fun percentText(ratio: BigDecimal, fractionDigits: IntRange): String =
    percentValueText(ratio.movePointRight(PERCENT_SCALE), fractionDigits)

/**
 * 替百分數加上負號與百分比符號
 *
 * @param percent 百分數
 * @param fractionDigits 最少與最多的小數位數
 * @return 例如「-12.3%」
 */
private fun percentValueText(percent: BigDecimal, fractionDigits: IntRange): String =
    percent.minusSign() + percent.toUnsignedText(fractionDigits) + "%"

/**
 * 把變化比值寫成箭頭與百分比
 *
 * @param change 變化比值
 * @return 例如「↑ 12.3%」
 */
private fun trendText(change: BigDecimal): String {
    val arrow = if (change.signum() < 0) "↓" else "↑"
    return "$arrow ${percentText(change.abs(), changeFractionDigits)}"
}
