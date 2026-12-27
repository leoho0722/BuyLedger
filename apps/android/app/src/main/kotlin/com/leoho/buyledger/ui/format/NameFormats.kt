package com.leoho.buyledger.ui.format

import com.leoho.buyledger.shared.coremodel.trimmedWhitespace
import java.util.Currency
import java.util.Locale

/** 正體中文分隔項目的頓號，類別與開團名稱在英文介面也使用它 */
private const val IDEOGRAPHIC_COMMA = "、"

/**
 * 以頓號連接名稱，例如類別與開團；兩種語言的結果相同
 *
 * @param names 依顯示順序的名稱
 * @param omitsBlank 是否去掉名稱頭尾的空白並略過空白的名稱
 * @return 例如「服飾、公仔」；沒有名稱時是空字串
 */
fun joinNames(names: List<String>, omitsBlank: Boolean = false): String {
    val shownNames = if (omitsBlank) names.map { it.trimmedWhitespace() }.filter { it.isNotEmpty() } else names
    return shownNames.joinToString(IDEOGRAPHIC_COMMA)
}

/**
 * 以「和」連接同時成立的項目，例如付款方式的分類
 *
 * @param items 依顯示順序的項目
 * @param locale 畫面使用的語言
 * @return 例如「無卡和銀行匯款」與「Cardless and Bank Transfer」；沒有項目時是空字串
 */
fun formatConjunction(items: List<String>, locale: Locale): String {
    val last = items.lastOrNull() ?: return ""
    val leading = items.dropLast(1)
    if (leading.isEmpty()) return last
    return when (DisplayLanguage.of(locale)) {
        DisplayLanguage.TRADITIONAL_CHINESE -> leading.joinToString(IDEOGRAPHIC_COMMA) + "和" + last
        DisplayLanguage.ENGLISH -> leading.joinToString(", ") + (if (leading.size > 1) ", and " else " and ") + last
    }
}

/**
 * 顯示幣別：正體中文是幣別名稱，英文是代碼
 *
 * @param currencyCode ISO 4217 代碼
 * @param locale 畫面使用的語言
 * @return 例如「日圓」與「JPY」；系統沒有名稱時是代碼
 */
fun currencyName(currencyCode: String, locale: Locale): String {
    val language = DisplayLanguage.of(locale)
    if (language == DisplayLanguage.ENGLISH) return currencyCode
    return systemCurrencyName(currencyCode, language) ?: currencyCode
}

/**
 * 取得幣別選擇器搜尋用的完整名稱；英文的選項只顯示代碼，仍然可以用名稱搜尋
 *
 * @param currencyCode ISO 4217 代碼
 * @param locale 畫面使用的語言
 * @return 例如「新台幣」與「New Taiwan Dollar」；系統沒有名稱時是空字串
 */
fun currencySearchName(currencyCode: String, locale: Locale): String =
    systemCurrencyName(currencyCode, DisplayLanguage.of(locale)).orEmpty()

/**
 * 以系統資料查找幣別名稱
 *
 * @param currencyCode ISO 4217 代碼
 * @param language 名稱的語言
 * @return 幣別名稱；系統不認得代碼或沒有名稱時為 `null`
 */
private fun systemCurrencyName(currencyCode: String, language: DisplayLanguage): String? = try {
    // 沒有名稱時系統回傳代碼
    Currency.getInstance(currencyCode).getDisplayName(language.nameLocale).takeIf { it != currencyCode }
} catch (_: IllegalArgumentException) {
    null
}
