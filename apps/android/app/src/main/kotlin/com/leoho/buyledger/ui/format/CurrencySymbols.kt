package com.leoho.buyledger.ui.format

import android.graphics.Paint

/** 兩種語言相同的貨幣符號 */
private val commonSymbols = mapOf(
    "BRL" to "R$",
    "CAD" to "CA$",
    "CNY" to "CN¥",
    "EUR" to "€",
    "GBP" to "£",
    "HKD" to "HK$",
    "ILS" to "₪",
    "INR" to "₹",
    "JPY" to "¥",
    "MXN" to "MX$",
    "NZD" to "NZ$",
    "VND" to "₫",
    "XAF" to "FCFA",
    "XCD" to "EC$",
    "XCG" to "Cg.",
    "XOF" to "F\u202FCFA",
    "XPF" to "CFPF",
)

/** 正體中文才有的貨幣符號 */
private val chineseSymbols = mapOf(
    "AUD" to "AU$",
    "KRW" to "\uFFE6",
    "SAR" to "\u20C1",
    "TWD" to "$",
    "USD" to "US$",
)

/** 英文才有的貨幣符號 */
private val englishSymbols = mapOf(
    "AUD" to "A$",
    "KRW" to "₩",
    "PHP" to "₱",
    "SAR" to "\u200E\u20C1\u00A0",
    "TWD" to "NT$",
    "USD" to "$",
)

/**
 * 放在金額前面的貨幣符號
 *
 * 不使用系統的貨幣符號：它依 Android 版本而異，金額要和 iOS 逐字元相同
 *
 * @param currencyCode ISO 4217 代碼
 * @param language 格式採用的語言
 * @param hasGlyph 字型能不能顯示一個字元
 * @return 沒有符號或字型無法顯示符號的幣別是代碼；以字母或句點結尾時包含和數字之間的不換行空格
 */
internal fun currencyPrefix(
    currencyCode: String,
    language: DisplayLanguage,
    hasGlyph: (Char) -> Boolean,
): String {
    val symbols = when (language) {
        DisplayLanguage.TRADITIONAL_CHINESE -> chineseSymbols
        DisplayLanguage.ENGLISH -> englishSymbols
    }
    val symbol = (symbols[currencyCode] ?: commonSymbols[currencyCode])
        ?.takeIf { text -> text.all { it.isInvisible() || hasGlyph(it) } }
        ?: currencyCode
    val needsSpace = symbol.lastOrNull()?.let { it.isLetter() || it == '.' } == true
    return if (needsSpace) "$symbol\u00A0" else symbol
}

/**
 * 系統字型能不能顯示一個字元；較舊的 Android 沒有新的貨幣符號，會畫成方框
 *
 * @param character 要顯示的字元
 * @return 字型有這個字元時為 `true`
 */
internal fun systemFontHasGlyph(character: Char): Boolean = Paint().hasGlyph(character.toString())

/**
 * 是不是沒有外觀的字元，例如空格與控制文字方向的記號
 *
 * @receiver 符號裡的字元
 * @return 不需要字型顯示時為 `true`
 */
private fun Char.isInvisible(): Boolean = isWhitespace() || category == CharCategory.FORMAT
