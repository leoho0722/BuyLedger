package com.leoho.buyledger.shared.coremodel

/**
 * 視為空白的字元，和 Swift 的 `CharacterSet.whitespacesAndNewlines` 相同
 *
 * 以逐一列舉的結果為準：Apple 文件寫的是 Unicode 的 `Z` 類、U+000A 到 U+000D 與 U+0085，
 * 實際還包含 tab (U+0009) 與零寬空格 (U+200B)
 */
private const val WHITESPACE =
    "\u0009\u000A\u000B\u000C\u000D\u0020\u0085\u00A0\u1680" +
        "\u2000\u2001\u2002\u2003\u2004\u2005\u2006\u2007\u2008\u2009\u200A\u200B" +
        "\u2028\u2029\u202F\u205F\u3000"

/**
 * 去掉頭尾的空白與換行
 *
 * 公式與訂單的文字一律用這個函式：Kotlin 的 `trim()` 認定的空白和 Swift 不同，
 * 例如它會去掉 U+001C，也不會去掉 U+200B
 *
 * @return 去掉之後的字串；整個字串都是空白時是空字串
 */
public fun String.trimmedWhitespace(): String = trim { it in WHITESPACE }
